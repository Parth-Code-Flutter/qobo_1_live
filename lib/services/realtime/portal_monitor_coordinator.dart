import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/repo/support/support_repo.dart';
import 'package:qobo_one_live/routes/app_pages.dart';
import 'package:qobo_one_live/services/chat/chat_session_service.dart';
import 'package:qobo_one_live/services/emojis/emoji_catalog_store.dart';
import 'package:qobo_one_live/services/firebase/fcm_token_sync_service.dart';
import 'package:qobo_one_live/services/gifts/gift_catalog_store.dart';
import 'package:qobo_one_live/services/realtime/user_realtime_socket_service.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:qobo_one_live/utils/api_response_utils.dart';
import 'package:qobo_one_live/utils/app_dialogs/common_app_dialog.dart';
import 'package:qobo_one_live/utils/app_widgets/app_spaces.dart';
import 'package:qobo_one_live/utils/app_widgets/app_text_field.dart';
import 'package:qobo_one_live/utils/local_storage/controllers/local_storage_controller.dart';
import 'package:qobo_one_live/utils/logger_utils/logger_utils.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';
import 'package:qobo_one_live/utils/toast_utils/app_toast.dart';

/// Applies User Portal monitor and CS events without changing room join,
/// gift send, or the normal host end-live path.
class PortalMonitorCoordinator extends GetxService {
  PortalMonitorCoordinator({SupportRepo? supportRepo})
    : _supportRepo = supportRepo ?? SupportRepo();

  final SupportRepo _supportRepo;
  bool _listening = false;
  bool _signingOut = false;

  static Future<void> ensureStarted() async {
    final coordinator = Get.isRegistered<PortalMonitorCoordinator>()
        ? Get.find<PortalMonitorCoordinator>()
        : Get.put(PortalMonitorCoordinator(), permanent: true);
    await UserRealtimeSocketService.ensureConnected();
    coordinator._startListening();
  }

  void _startListening() {
    if (_listening) return;
    if (!Get.isRegistered<UserRealtimeSocketService>()) return;
    Get.find<UserRealtimeSocketService>().addPortalMonitorListener(_onEvent);
    _listening = true;
    LoggerUtils.logInfo('PortalMonitor: listening');
  }

  void _onEvent(String event, Map<String, dynamic> data) {
    final payload = _unwrap(data);
    switch (event) {
      case 'room_seat_lock_updated':
        _applySeatLocks(payload);
      case 'room_closed':
      case 'force_end_live':
        unawaited(_closeRoom(payload));
      case 'account_status_changed':
        unawaited(_onAccountStatus(payload));
    }
  }

  void _applySeatLocks(Map<String, dynamic> payload) {
    final live = _live;
    if (live == null) return;
    final roomId = _string(payload, const ['roomId', 'room_id']);
    if (!live.matchesPortalRoom(roomId, null)) return;
    live.applyPortalSeatLocks(
      lockAll: _isTrue(payload['lockAll'] ?? payload['lock_all']),
      lockedSeats: _seatNumbers(payload['lockedSeats'] ?? payload['locked_seats']),
    );
  }

  Future<void> _closeRoom(Map<String, dynamic> payload) async {
    final live = _live;
    if (live == null) return;
    final roomId = _string(payload, const ['roomId', 'room_id']);
    final liveId = _string(payload, const [
      'liveStreamingId',
      'live_streaming_id',
      'liveStreamId',
    ]);
    if (!live.matchesPortalRoom(roomId, liveId)) return;
    final reason = _string(payload, const ['reason', 'message']);
    await live.forceClosedByPortal(
      reason: reason.isEmpty ? 'This room was closed by a monitor.' : reason,
    );
  }

  Future<void> _onAccountStatus(Map<String, dynamic> payload) async {
    final status = _string(payload, const ['status']).toLowerCase();
    if (status == 'active') {
      final context = Get.context;
      if (context != null) {
        AppToast.showSuccess(
          context,
          'Your account is active again.',
          title: 'Account',
        );
      }
      return;
    }
    if (status != 'banned' && status != 'suspended') return;
    if (_signingOut) return;
    _signingOut = true;
    final phone = _currentPhone();
    final by = _string(payload, const ['updatedBy', 'updated_by']);
    final label = status == 'banned' ? 'banned' : 'suspended';
    final reason = by.isEmpty
        ? 'Your account was $label.'
        : 'Your account was $label by $by.';
    try {
      final live = _live;
      if (live != null) {
        await live.forceClosedByPortal(reason: reason, showDialog: false);
      }
      await _signOut();
      await Future<void>.delayed(const Duration(milliseconds: 350));
      await _offerAppeal(phone: phone, status: status, reason: reason);
    } finally {
      _signingOut = false;
    }
  }

  Future<void> _offerAppeal({
    required String phone,
    required String status,
    required String reason,
  }) async {
    final appeal = await CommonAppDialog.confirm(
      title: status == 'banned' ? 'Account banned' : 'Account suspended',
      message: '$reason You can send an appeal for the support team to review.',
      confirmLabel: 'Appeal',
      cancelLabel: 'Close',
      icon: Icons.gpp_bad_rounded,
      destructive: true,
      barrierDismissible: false,
    );
    if (appeal == true) {
      await _showAppealForm(phone);
    }
  }

  Future<void> _showAppealForm(String phone) async {
    final phoneController = TextEditingController(text: phone);
    final subjectController = TextEditingController(text: 'Unban appeal');
    final descriptionController = TextEditingController();
    try {
      await Get.dialog<void>(
        _AppealFormDialog(
          phoneController: phoneController,
          subjectController: subjectController,
          descriptionController: descriptionController,
          onSubmit: () => _submitAppeal(
            phone: phoneController.text.trim(),
            subject: subjectController.text.trim(),
            description: descriptionController.text.trim(),
          ),
        ),
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.72),
      );
    } finally {
      phoneController.dispose();
      subjectController.dispose();
      descriptionController.dispose();
    }
  }

  Future<void> _submitAppeal({
    required String phone,
    required String subject,
    required String description,
  }) async {
    final context = Get.context;
    if (phone.isEmpty || subject.isEmpty || description.isEmpty) {
      if (context != null) {
        AppToast.showWarning(
          context,
          'Phone, subject, and description are required.',
          title: 'Appeal',
        );
      }
      return;
    }
    final response = await _supportRepo.createPublicTicket(
      phone: phone,
      subject: subject,
      description: description,
    );
    final messenger = Get.context;
    if (!_appealAccepted(response)) {
      if (messenger != null) {
        AppToast.showError(
          messenger,
          response?['message']?.toString() ?? 'Unable to send the appeal.',
          title: 'Appeal',
        );
      }
      return;
    }
    if (Get.isDialogOpen == true) Get.back();
    if (messenger != null) {
      AppToast.showSuccess(
        messenger,
        'Appeal sent. Support will review it.',
        title: 'Appeal',
      );
    }
  }

  Future<void> _signOut() async {
    try {
      if (Get.isRegistered<ChatSessionService>()) {
        await Get.find<ChatSessionService>().signOut();
      }
      await UserRealtimeSocketService.ensureDisconnected();
      if (Get.isRegistered<FcmTokenSyncService>()) {
        Get.find<FcmTokenSyncService>().clearCachedToken();
      }
      if (Get.isRegistered<UserSessionController>()) {
        await Get.find<UserSessionController>().clearSession();
      }
      await LocalStorage.shared.clearAllData();
      if (Get.isRegistered<GiftCatalogStore>()) {
        Get.find<GiftCatalogStore>().endSession();
      }
      if (Get.isRegistered<EmojiCatalogStore>()) {
        Get.find<EmojiCatalogStore>().endSession();
      }
    } catch (e) {
      LoggerUtils.logWarning('PortalMonitor: sign out — $e');
    }
    if (Get.currentRoute != Routes.AUTH_LOGIN) {
      Get.offAllNamed(Routes.AUTH_LOGIN);
    }
  }

  LiveBroadcastController? get _live =>
      Get.isRegistered<LiveBroadcastController>()
      ? Get.find<LiveBroadcastController>()
      : null;

  String _currentPhone() {
    if (!Get.isRegistered<UserSessionController>()) return '';
    return Get.find<UserSessionController>().phone.trim();
  }

  Map<String, dynamic> _unwrap(Map<String, dynamic> data) {
    final nested = data['data'];
    if (nested is! Map) return data;
    return <String, dynamic>{
      ...data,
      ...nested.map((key, value) => MapEntry(key.toString(), value)),
    };
  }

  String _string(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key]?.toString().trim() ?? '';
      if (value.isNotEmpty && value != 'null') return value;
    }
    return '';
  }

  bool _appealAccepted(Map<String, dynamic>? response) {
    if (response == null) return false;
    if (ApiResponseUtils.isBodySuccess(response)) return true;
    if (response['success'] == true) return true;
    final status = response['status']?.toString().trim().toLowerCase() ?? '';
    return status == 'success' || status == 'ok' || status == 'true';
  }

  bool _isTrue(dynamic value) {
    if (value is bool) return value;
    final text = value?.toString().trim().toLowerCase() ?? '';
    return text == 'true' || text == '1';
  }

  List<int> _seatNumbers(dynamic raw) {
    if (raw is! List) return const [];
    final seats = <int>[];
    for (final item in raw) {
      final seatNo = item is int ? item : int.tryParse(item.toString());
      if (seatNo != null && seatNo > 0) seats.add(seatNo);
    }
    return seats;
  }
}

class _AppealFormDialog extends StatelessWidget {
  const _AppealFormDialog({
    required this.phoneController,
    required this.subjectController,
    required this.descriptionController,
    required this.onSubmit,
  });

  final TextEditingController phoneController;
  final TextEditingController subjectController;
  final TextEditingController descriptionController;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2A1848), Color(0xFF140C22)],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText(
                  text: 'Appeal',
                  style: TextStyles.kSemiBoldPoppins(
                    fontSize: TextStyles.k18FontSize,
                    colors: Colors.white,
                  ),
                ),
                Spacing.v8,
                AppText(
                  text: 'Tell support what happened. This is sent without a login.',
                  style: TextStyles.kRegularPoppins(
                    fontSize: TextStyles.k12FontSize,
                    colors: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
                Spacing.v16,
                AppTextField(
                  controller: phoneController,
                  fieldTitle: 'Phone',
                  hintText: 'Phone number',
                  textInputType: TextInputType.phone,
                ),
                Spacing.v12,
                AppTextField(
                  controller: subjectController,
                  fieldTitle: 'Subject',
                  hintText: 'Subject',
                ),
                Spacing.v12,
                AppTextField(
                  controller: descriptionController,
                  fieldTitle: 'Description',
                  hintText: 'What should support review?',
                  maxLines: 4,
                ),
                Spacing.v16,
                Row(
                  children: [
                    Expanded(
                      child: _AppealButton(
                        label: 'Close',
                        filled: false,
                        onTap: Get.back,
                      ),
                    ),
                    Spacing.h12,
                    Expanded(
                      child: _AppealButton(
                        label: 'Send',
                        filled: true,
                        onTap: onSubmit,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppealButton extends StatelessWidget {
  const _AppealButton({
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: filled
              ? const LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFFDB2777)],
                )
              : null,
          border: filled
              ? null
              : Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Center(
              child: AppText(
                text: label,
                style: TextStyles.kSemiBoldPoppins(
                  fontSize: TextStyles.k14FontSize,
                  colors: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
