import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:qobo_one_live/app/splash/splash/views/splash_view.dart';
import 'package:url_launcher/url_launcher.dart';

const _key = 'minimumAndroidBuild';

Future<bool> requiresAndroidUpdate() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    final package = await PackageInfo.fromPlatform().timeout(
      const Duration(seconds: 3),
    );
    final installed = int.parse(package.buildNumber);
    final config = FirebaseRemoteConfig.instance;
    await config.ensureInitialized().timeout(const Duration(seconds: 3));
    return await checkMinimumBuild(
      installed,
      () => config.getInt(_key),
      () async {
        await config.setConfigSettings(
          RemoteConfigSettings(
            fetchTimeout: const Duration(seconds: 4),
            minimumFetchInterval: const Duration(minutes: 5),
          ),
        );
        await config.fetchAndActivate().timeout(const Duration(seconds: 5));
      },
    );
  } catch (error) {
    debugPrint('Android update settings unavailable: $error');
    return false;
  }
}

@visibleForTesting
Future<bool> checkMinimumBuild(
  int installed,
  int Function() minimum,
  Future<void> Function() refresh,
) async {
  try {
    await refresh();
  } catch (error) {
    debugPrint('Using cached minimum Android build: $error');
  }
  return installed < minimum();
}

Future<void> openAndroidUpdate() async {
  try {
    final info = await InAppUpdate.checkForUpdate().timeout(
      const Duration(seconds: 10),
    );
    if ((info.updateAvailability == UpdateAvailability.updateAvailable &&
            info.immediateUpdateAllowed) ||
        info.updateAvailability ==
            UpdateAvailability.developerTriggeredUpdateInProgress) {
      final result = await InAppUpdate.performImmediateUpdate();
      if (result != AppUpdateResult.inAppUpdateFailed) return;
    }
  } catch (error) {
    debugPrint('Opening Play listing after update flow unavailable: $error');
  }
  final package = (await PackageInfo.fromPlatform().timeout(
    const Duration(seconds: 3),
  )).packageName;
  final opened = await launchUrl(
    Uri.https('play.google.com', '/store/apps/details', {'id': package}),
    mode: LaunchMode.externalApplication,
  );
  if (!opened) throw StateError('Google Play unavailable');
}

class AndroidUpdateGate extends StatefulWidget {
  const AndroidUpdateGate({
    super.key,
    required this.check,
    required this.update,
    required this.onAllowed,
  });

  final Future<bool> Function() check;
  final Future<void> Function() update;
  final Future<void> Function() onAllowed;

  @override
  State<AndroidUpdateGate> createState() => _AndroidUpdateGateState();
}

class _AndroidUpdateGateState extends State<AndroidUpdateGate>
    with WidgetsBindingObserver {
  bool busy = false;
  bool started = false;
  String? message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _run(false);
  }

  Future<void> _run(bool openPlay) async {
    if (busy || started) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (await widget.check()) {
        if (!openPlay) return;
        await widget.update();
        if (await widget.check()) return;
      }
      if (!mounted) return;
      started = true;
      await widget.onAllowed();
    } catch (_) {
      started = false;
      if (mounted) {
        setState(
          () => message = 'Unable to finish the update. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: PopScope(
      canPop: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ExcludeSemantics(child: SplashView()),
          const ModalBarrier(dismissible: false, color: Colors.black54),
          SafeArea(
            child: AlertDialog(
              backgroundColor: kColorWalletCardBgTop,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
                side: const BorderSide(color: kColorWalletCardBorder),
              ),
              icon: Center(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        kColorVideoPreviewGradientStart,
                        kColorDiscoverChip,
                      ],
                    ),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Icon(
                      Icons.system_update_rounded,
                      size: 32,
                      color: kColorPrimary,
                    ),
                  ),
                ),
              ),
              title: const Text(
                'Update required',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: kColorBottomNav,
                ),
              ),
              content: Text(
                message ?? 'Get the latest version of Qobo to continue.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: kColorTextGrey, height: 1.45),
              ),
              scrollable: true,
              actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: const ShapeDecoration(
                      shape: StadiumBorder(),
                      gradient: LinearGradient(
                        colors: [
                          kColorLiveBadgeBackground,
                          kColorDiscoverJoinNow,
                        ],
                      ),
                    ),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        disabledBackgroundColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 50),
                      ),
                      onPressed: busy ? null : () => _run(true),
                      child: busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                                semanticsLabel: 'Checking update',
                              ),
                            )
                          : const Text(
                              'Update on Google Play',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
