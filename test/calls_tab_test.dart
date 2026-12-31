import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qobo_one_live/app/user_flow/call/widgets/call_host_card.dart';
import 'package:qobo_one_live/app/bottom_nav/controllers/bottom_nav_controller.dart';
import 'package:qobo_one_live/app/bottom_nav/views/bottom_nav_view.dart';
import 'package:qobo_one_live/app/user_flow/call/controllers/calls_tab_controller.dart';
import 'package:qobo_one_live/app/user_flow/call/views/calls_tab_view.dart';
import 'package:qobo_one_live/app/user_flow/messages/messages_tab/controllers/messages_tab_controller.dart';
import 'package:qobo_one_live/app/user_flow/call/models/call_host.dart';
import 'package:qobo_one_live/repo/call/call_repo.dart';
import 'package:qobo_one_live/repo/pk/pk_repo.dart';
import 'package:qobo_one_live/repo/room/room_repo.dart';
import 'package:qobo_one_live/app/user_flow/live_room/controllers/live_room_controller.dart';
import 'package:qobo_one_live/routes/app_pages.dart';
import 'package:qobo_one_live/services/chat/chat_call_service.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:qobo_one_live/utils/alert_message_utils/alert_message_utils.dart';
import 'package:qobo_one_live/utils/app_widgets/safe_network_avatar.dart';
import 'package:qobo_one_live/utils/local_storage/controllers/local_storage_controller.dart';
import 'package:toastification/toastification.dart';

typedef _Json = Map<String, dynamic>;

final _now = DateTime.now();

_Json _call(
  String id,
  String name, {
  String direction = 'incoming',
  String status = 'completed',
  String type = 'voice',
  int seconds = 0,
  int daysAgo = 0,
  String kind = 'direct_call',
}) => {
  'id': id,
  'kind': kind,
  'direction': direction,
  'status': status,
  'callType': type,
  'peer': {'userId': 'u-$name', 'name': name, 'isOnline': true},
  'startedAt': DateTime(
    _now.year,
    _now.month,
    _now.day - daysAgo,
    0,
    int.parse(id),
  ).toUtc().toIso8601String(),
  'durationSeconds': seconds,
};

class _Calls extends CallRepo {
  List<_Json> history = [];
  bool online = true;
  _Json? reply = {'statusCode': 0, 'message': 'She is offline.'};
  final started = <String>[];
  final filters = <String>[];

  @override
  Future<_Json?> getHistory({
    String filter = 'all',
    String callType = 'all',
    int page = 1,
    int limit = 30,
    bool isShowLoader = false,
  }) async {
    if (!online) return null;
    filters.add('$filter/$callType');
    return {
      'statusCode': 1,
      'data': [
        for (final c in history)
          if (c['callType'] == callType) c,
      ],
    };
  }

  @override
  Future<_Json?> searchUsers({
    required String query,
    int page = 1,
    int limit = 20,
    bool isShowLoader = false,
  }) async => {
    'statusCode': 1,
    'data': [
      {'userId': 'u9', 'name': 'Meera', 'username': 'meera'},
      {'userId': 'u8', 'name': 'Tara', 'username': 'tara', 'busy': true},
    ],
  };

  @override
  Future<_Json?> startDirectCall({
    required String calleeUserId,
    required String callType,
    bool isShowLoader = true,
  }) async {
    started.add('$calleeUserId/$callType');
    return reply;
  }
}

_Json _room(String id, String host, {String? type, int viewers = 0}) => {
  'id': id,
  'type': ?type,
  'name': 'Room $id',
  'hostId': 'u-$host',
  'host': {'id': 'u-$host', 'name': host},
  'viewerCount': viewers,
  'heatScore': 99999,
};

class _Rooms extends RoomRepo {
  final lists = <String, List<_Json>?>{'audio': [], 'video': [], 'live': []};

  _Json? _reply(String type) {
    final list = lists[type];
    return list == null ? null : {'statusCode': 1, 'data': list};
  }

  @override
  Future<_Json?> listActiveRooms({
    String? type,
    String? country,
    String? category,
    int page = 1,
    int limit = 20,
    bool isShowLoader = true,
  }) async => _reply(type!);

  @override
  Future<_Json?> listLiveStreaming({
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
    bool isShowLoader = false,
  }) async => _reply('live');
}

class _Pk extends PkRepo {
  _Json? battle;
  final asked = <String>[];

  @override
  Future<_Json?> getActivePk({
    required String roomId,
    bool isShowLoader = false,
  }) async {
    asked.add(roomId);
    final b = battle;
    final isIn = b != null && [b['room1Id'], b['room2Id']].contains(roomId);
    return {
      'statusCode': 1,
      'data': {'battle': isIn ? b : null},
    };
  }
}

/// The real join code, without the lists of the Live tab.
class _LiveRooms extends LiveRoomController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Loader extends AlertMessageUtils {
  @override
  void showProgressDialog({String? msg}) {}

  @override
  void hideProgressDialog() {}
}

class _Nav extends BottomNavController {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  // ignore: must_call_super
  void onReady() {}
}

class _Messages extends MessagesTabController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

void main() {
  late _Calls api;
  late _Rooms rooms;
  late _Pk pk;
  late CallsTabController calls;
  final stored = <String, String>{};
  final opened = <(String, Map)>[];

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    stored.clear();
    opened.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async {
            final args = call.arguments as Map;
            if (call.method == 'write') {
              stored['${args['key']}'] = '${args['value']}';
            }
            return call.method == 'read' ? stored[args['key']] : null;
          },
        );
    LocalStorage.ensureRegistered();
    Get.put<AlertMessageUtils>(_Loader());
    await Get.put(
      UserSessionController(),
    ).saveProfile({'id': 'me', 'name': 'Aarav'});
    api = _Calls();
    rooms = _Rooms();
    pk = _Pk();
    calls = Get.put(
      CallsTabController(callRepo: api, roomRepo: rooms, pkRepo: pk),
    );
  });

  tearDown(Get.reset);

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ToastificationWrapper(
        child: ScreenUtilInit(
          builder: (_, _) => GetMaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                // The live bars never settle.
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: const Scaffold(body: CallsTabView()),
            getPages: [
              for (final name in [
                Routes.LIVE_BROADCAST,
                Routes.LIVE_ROOM_CREATE,
                Routes.DISCOVER_PUBLIC_PROFILE,
                Routes.TRANSACTION_HISTORY,
              ])
                GetPage(
                  name: name,
                  page: () {
                    opened.add((name, Get.arguments as Map));
                    return Scaffold(appBar: AppBar(), body: Text('at $name'));
                  },
                ),
            ],
          ),
        ),
      ),
    );
    await calls.refreshTab(isOpen: true);
    await tester.pump();
  }

  Future<void> showHistory(WidgetTester tester) async {
    await show(tester);
    await tester.tap(find.byTooltip('Call history'));
    await tester.pumpAndSettle();
  }

  void goLive() {
    rooms.lists['live'] = [
      {..._room('s1', 'Priya', viewers: 2100), 'liveStreamingId': 'ls_1'},
    ];
    rooms.lists['audio'] = [_room('a1', 'Rohan', type: 'audio', viewers: 450)];
    rooms.lists['video'] = [
      _room('v1', 'Neha', type: 'video', viewers: 1200),
      _room('v2', 'me', type: 'video'),
      // Also in the live-stream list.
      {..._room('s1', 'Priya', type: 'video'), 'zegoLiveId': 'ls_1'},
    ]..[1]['host'] = {'id': 'me', 'name': 'Aarav'};
  }

  List<String> names() => [for (final h in calls.visibleHosts) h.name];

  test('live hosts are listed once, by viewers, without me', () async {
    goLive();
    await calls.refreshTab(isOpen: true);
    expect(names(), ['Priya', 'Neha', 'Rohan']);
    expect(calls.hosts.map((h) => h.status), [
      'Live Stream | 2.1k watching',
      'Live Video Room | 1.2k watching',
      'Live Audio Room | 450 listening',
    ]);
    calls.category.value = CallCategory.live;
    expect(names(), ['Priya']);
    calls.category.value = CallCategory.audio;
    expect(names(), ['Rohan']);
  });

  test('a battle marks both hosts and is dropped when it ends', () async {
    goLive();
    pk.battle = {
      'id': 'b1',
      'room1Id': 'ls_1',
      'room2Id': 'v1',
      'status': 'active',
      'remainingSeconds': 100,
    };
    await calls.refreshTab(isOpen: true);
    calls.category.value = CallCategory.pk;
    expect(names(), ['Priya', 'Neha']);
    pk.battle = null;
    await calls.fetchHosts();
    expect(names(), isEmpty);
  });

  test('rooms that say whether they battle are not asked', () async {
    rooms.lists['video'] = [
      {..._room('v1', 'Neha'), 'isPkActive': true},
      {..._room('v2', 'Tara'), 'isPkActive': false},
    ];
    await calls.fetchHosts();
    calls.category.value = CallCategory.pk;
    expect(names(), ['Neha']);
    expect(pk.asked, isEmpty);
  });

  test('a list that fails keeps its hosts', () async {
    goLive();
    await calls.fetchHosts();
    rooms.lists
      ..['audio'] = null
      ..['video'] = [];
    await calls.fetchHosts();
    expect(names(), ['Priya', 'Rohan']);
    expect(calls.hostsFailed.value, isFalse);
  });

  testWidgets('a host card calls by voice and by video', (tester) async {
    goLive();
    await show(tester);
    expect(find.bySemanticsLabel('All, 3 live'), findsOneWidget);
    for (final (label, type) in [
      ('Audio Call', 'voice'),
      ('Video Call', 'video'),
    ]) {
      await tester.tap(find.bySemanticsLabel('$label Neha'));
      await tester.pumpAndSettle();
      expect(api.started.last, 'u-Neha/$type');
      expect(find.text('She is offline.'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('PK Battle'));
    await tester.pumpAndSettle();
    expect(find.text('No PK battles right now'), findsOneWidget);
  });

  testWidgets('an empty filter looks like its room tab', (tester) async {
    await show(tester);
    for (final (chip, title, button) in [
      (null, 'No one is live right now', 'Discover people'),
      ('Audio', 'No audio rooms live', 'Create audio room'),
      ('Video', 'No video rooms yet', 'Start video room'),
      ('Live', 'No live streams yet', null),
    ]) {
      if (chip != null) {
        await tester.tap(find.text(chip));
        await tester.pumpAndSettle();
      }
      expect(find.text(title), findsOneWidget);
      if (button != null) expect(find.text(button), findsOneWidget);
    }
    for (final (chip, button, type) in [
      ('Audio', 'Create audio room', 'AUDIO'),
      ('Video', 'Start video room', 'VIDEO'),
    ]) {
      await tester.tap(find.text(chip));
      await tester.pumpAndSettle();
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(opened.last.$1, Routes.LIVE_ROOM_CREATE);
      expect(opened.last.$2, {'type': type});
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('cards ring, but keep still when less motion is asked for', (
    tester,
  ) async {
    final called = <ChatCallType>[];
    Widget card({required bool still}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Scaffold(
          body: CallHostCard(
            host: CallHost.fromRoom(_room('v1', 'Neha')),
            inBattle: false,
            flipped: true,
            onOpen: () {},
            onCall: called.add,
          ),
        ),
      ),
    );
    await tester.pumpWidget(card(still: false));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.tap(find.bySemanticsLabel('Video Call Neha'));
    await tester.tap(find.bySemanticsLabel('Audio Call Neha'));
    expect(called, [ChatCallType.video, ChatCallType.voice]);
    await tester.pumpWidget(card(still: true));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('opening the history clears the badge', (tester) async {
    await show(tester);
    api.history = [_call('2', 'Asha', status: 'missed')];
    await calls.fetchHistory();
    await tester.pump();
    expect(calls.missedCount.value, 1);
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byTooltip('Call history'));
    await tester.pumpAndSettle();
    expect(calls.missedCount.value, 0);
    await tester.tap(find.text('Missed'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(calls.historyFilter.value, 'all');
    expect(calls.missedCount.value, 0);
  });

  test('only calls are listed, newest first', () async {
    api.history = [
      _call('1', 'Asha'),
      _call('3', 'Room', kind: 'room_join'),
      _call('5', 'Neha', type: 'video'),
      _call('4', 'Riya'),
    ];
    await calls.refreshTab(isOpen: true);
    expect(calls.historyItems.map((c) => c['title']), ['Neha', 'Riya', 'Asha']);
    expect(api.filters, ['all/voice', 'all/video']);
  });

  test('the badge counts missed calls until the history is opened', () async {
    api.history = [_call('1', 'Old', status: 'missed', direction: 'missed')];
    await calls.refreshTab(isOpen: false);
    expect(calls.missedCount.value, 0, reason: 'first run');

    api.history = [
      ...api.history,
      _call('2', 'Asha', status: 'missed'),
      _call('3', 'Neha', direction: 'missed', type: 'video'),
      _call('4', 'Riya', status: 'missed', direction: 'outgoing'),
    ];
    await calls.refreshTab(isOpen: false);
    expect(calls.missedCount.value, 2, reason: 'not the call I made');

    await calls.refreshTab(isOpen: true);
    expect(calls.missedCount.value, 2, reason: 'the history is not open yet');
  });

  testWidgets('history shows days, details and calls back', (tester) async {
    api.history = [
      _call('9', 'Priya', status: 'missed'),
      _call('8', 'Neha', type: 'video', seconds: 728),
      _call('7', 'Riya', direction: 'outgoing', status: 'missed'),
      _call('6', 'Asha', seconds: 65, daysAgo: 1),
    ];
    await showHistory(tester);
    for (final text in [
      'Today',
      'Yesterday',
      'Missed voice call',
      'Video · 12 min 08 sec',
      'Voice · No answer',
      'Voice · 1 min 05 sec',
      '12:09 AM',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await tester.tap(find.byTooltip('Video call Priya'));
    await tester.pumpAndSettle();
    expect(api.started, ['u-Priya/video']);
    expect(find.text('She is offline.'), findsOneWidget);
  });

  testWidgets('the history opens the coins of the calls', (tester) async {
    await showHistory(tester);
    await tester.tap(find.text('Coins'));
    await tester.pumpAndSettle();
    expect(opened.last.$1, Routes.TRANSACTION_HISTORY);
    expect(opened.last.$2, {'scope': 'calls'});
  });

  testWidgets('a filter asks the server and says when it is empty', (
    tester,
  ) async {
    api.history = [_call('1', 'Asha')];
    await showHistory(tester);
    api.history = [];
    await tester.tap(find.text('Missed'));
    await tester.pump();
    await tester.pump();
    expect(api.filters.last, 'missed/video');
    expect(find.text('No missed calls'), findsOneWidget);
    expect(find.text('Asha'), findsNothing);
  });

  testWidgets('without a connection the calls on screen stay', (tester) async {
    api.online = false;
    await showHistory(tester);
    expect(find.text('Couldn’t load your calls'), findsOneWidget);
    api
      ..online = true
      ..history = [_call('1', 'Asha')];
    await calls.fetchHistory();
    await tester.pump();
    expect(find.text('Asha'), findsOneWidget);
    api.online = false;
    await calls.fetchHistory();
    await tester.pump();
    expect(find.text('Asha'), findsOneWidget);
  });

  testWidgets('people search starts a call, but not to a busy person', (
    tester,
  ) async {
    await show(tester);
    await tester.enterText(find.byType(TextField), 'a');
    await tester.pump();
    expect(find.text('No people found'), findsNothing);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('@meera'), findsOneWidget);
    await tester.tap(find.byTooltip('Voice call Tara'));
    await tester.tap(find.byTooltip('Voice call Meera'));
    await tester.pumpAndSettle();
    expect(api.started, ['u9/${ChatCallType.voice.name}']);
  });

  testWidgets('each live card opens its own room', (tester) async {
    Get.put<LiveRoomController>(_LiveRooms());
    goLive();
    final joins = <(String, Map)>[];
    final client = MockClient((request) async {
      joins.add((request.url.path, jsonDecode(request.body) as Map));
      return http.Response(jsonEncode({'statusCode': 1, 'data': {}}), 200);
    });
    await http.runWithClient(() async {
      await show(tester);
      for (final (count, name, roomId, type) in [
        (1, 'Priya', 's1', 'LIVE_STREAM'),
        (2, 'Neha', 'v1', 'VIDEO'),
        (3, 'Rohan', 'a1', 'AUDIO'),
      ]) {
        // The gap above the call buttons, not the name itself.
        final button = tester.getRect(
          find.bySemanticsLabel('Audio Call $name'),
        );
        await tester.tapAt(button.topLeft - const Offset(-60, 4));
        // The video engine gets a few seconds to shut down first.
        for (var i = 0; i < 20 && opened.length < count; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
        await tester.pumpAndSettle();
        final (route, args) = opened.last;
        expect(route, Routes.LIVE_BROADCAST, reason: name);
        expect(args['roomType'], type);
        expect(args['isHost'], isFalse);
        expect((args['roomData'] as Map)['room_id'], roomId);
        if (type == 'LIVE_STREAM') {
          expect((args['roomData'] as Map)['zegoLiveId'], 'ls_1');
        }
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
    }, () => client);
    expect(joins.map((j) => j.$1), [
      '/api/live-streaming/join',
      '/api/room/join',
      '/api/room/join',
    ]);
    expect(opened, hasLength(3));
    expect(api.started, isEmpty);
  });

  testWidgets('a room that has ended says so and opens nothing', (
    tester,
  ) async {
    Get.put<LiveRoomController>(_LiveRooms());
    rooms.lists['audio'] = [_room('a1', 'Rohan', type: 'audio')];
    await http.runWithClient(
      () async {
        await show(tester);
        await tester.tap(find.text('Rohan'));
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(find.text('This room has ended'), findsOneWidget);
        await tester.pump(const Duration(seconds: 10));
      },
      () => MockClient(
        (_) async => http.Response(
          jsonEncode({'statusCode': 0, 'message': 'This room has ended'}),
          200,
        ),
      ),
    );
    expect(opened, isEmpty);
  });

  testWidgets('the lists as the server documents them', (tester) async {
    // From CALLS_TAB_API_CHANGES_MOBILE_GUIDE.md, 2026-12-28.
    const settings = {
      'acceptsVoiceCall': true,
      'acceptsVideoCall': true,
      'voiceCoinsPerSecond': 0.5,
      'videoCoinsPerSecond': 1.0,
    };
    rooms.lists['audio'] = [
      {
        'id': 'room-uuid',
        'room_id': 'room-uuid',
        'roomId': 'room-uuid',
        'title': 'Evening Hangout',
        'type': 'audio',
        'status': 'active',
        'hostId': 'host-uuid',
        'hostName': 'Neha',
        'host': {'id': 'host-uuid', 'name': 'Neha'},
        'zegoLiveId': 'live_abc123_1798400000',
        'liveStreamingId': 'live_abc123_1798400000',
        'viewerCount': 4,
        'listenerCount': 2,
        'isPkActive': true,
        ...settings,
      },
    ];
    rooms.lists['live'] = [
      {
        'id': 'ls_xyz789',
        'dbId': 'stream-uuid',
        'liveStreamingId': 'ls_xyz789',
        'zegoLiveId': 'ls_xyz789',
        'name': 'Tara Live',
        'status': 'live',
        'hostId': 'host-2',
        'hostName': 'Tara',
        'viewerCount': 12,
        'isPkActive': false,
        'isVerified': true,
        ...settings,
        'acceptsVideoCall': false,
      },
    ];
    await show(tester);
    expect(names(), ['Tara', 'Neha']);
    expect(pk.asked, isEmpty);
    expect(find.text('Live Stream | 12 watching'), findsOneWidget);
    expect(find.text('Live Audio Room | 4 listening'), findsOneWidget);
    // Only Tara is marked as verified.
    expect(find.bySemanticsLabel(RegExp('Verified')), findsOneWidget);
    // The price is read out; the call screen shows it.
    expect(
      tester.getSemantics(find.bySemanticsLabel('Audio Call Tara')).value,
      '0.5 coins/sec',
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Video Call Neha')).value,
      '1 coin/sec',
    );

    // Tara turned video calls off.
    await tester.tap(find.bySemanticsLabel('Video Call Tara'));
    await tester.pumpAndSettle();
    expect(api.started, isEmpty);
    await tester.tap(find.bySemanticsLabel('Audio Call Tara'));
    await tester.pumpAndSettle();
    expect(api.started, ['host-2/voice']);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    calls.category.value = CallCategory.pk;
    await tester.pumpAndSettle();
    expect(names(), ['Neha']);
  });

  testWidgets('a 409 shows the server message and is not sent again', (
    tester,
  ) async {
    goLive();
    await show(tester);
    final sent = <String>[];
    await http.runWithClient(
      () async {
        final reply = await CallRepo().startDirectCall(
          calleeUserId: 'u-Neha',
          callType: 'voice',
        );
        api.reply = reply;
      },
      () => MockClient((request) async {
        sent.add(request.url.path);
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'Neha is live right now. Try again later.',
          }),
          409,
        );
      }),
    );
    expect(sent, ['/api/call/start']);
    await tester.tap(find.bySemanticsLabel('Audio Call Neha'));
    await tester.pumpAndSettle();
    expect(
      find.text('Neha is live right now. Try again later.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(calls.isStartingCall.value, isFalse);
  });

  testWidgets('history and search rows open the profile', (tester) async {
    api.history = [_call('1', 'Asha')];
    await showHistory(tester);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    expect(opened.last.$1, Routes.DISCOVER_PUBLIC_PROFILE);
    expect(opened.last.$2['userId'], 'u-Asha');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'me');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Meera'));
    await tester.pumpAndSettle();
    expect(opened.last.$2['userId'], 'u9');
  });

  testWidgets('a photo that arrives late stays off the next person', (
    tester,
  ) async {
    final late = Completer<http.Response>();
    await http.runWithClient(
      () async {
        Widget photo(String who) => MaterialApp(
          home: SafeNetworkAvatar(
            url: 'https://x.test/$who.png',
            size: 40,
            fallback: Text(who),
          ),
        );
        await tester.pumpWidget(photo('rohan'));
        await tester.pumpWidget(photo('neha'));
        late.complete(http.Response.bytes([1, 2, 3], 200));
        await tester.pump();
        await tester.pump();
        expect(find.text('neha'), findsOneWidget);
        expect(find.byType(Image), findsNothing);
      },
      () => MockClient(
        (request) async => request.url.path == '/rohan.png'
            ? late.future
            : http.Response('', 404),
      ),
    );
  });

  testWidgets('fits a small phone with large text', (tester) async {
    api.history = [
      _call('9', 'A very long display name here', status: 'missed'),
    ];
    rooms.lists['live'] = [
      {
        ..._room('s1', 'A very long display name here', viewers: 1234567),
        'voiceCoinsPerSecond': 12.25,
        'videoCoinsPerSecond': 24.5,
      },
    ];
    await show(tester, size: const Size(320, 568), textScale: 1.3);
    // The filter and the button, which drops "Call" here.
    expect(find.text('Audio'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Call history'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('six flat tabs in order, with the missed badge', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Get.put<MessagesTabController>(_Messages());
    final nav = Get.put<BottomNavController>(_Nav());
    nav.selectedIndex.value = BottomNavController.callsTabIndex;
    await tester.pumpWidget(const GetMaterialApp(home: BottomNavView()));
    await tester.pump();
    const labels = [
      'Live',
      'Rooms',
      'Calls',
      'Discover',
      'Messages',
      'Profile',
    ];
    final spots = [for (final l in labels) tester.getCenter(find.text(l).last)];
    expect(spots.map((s) => s.dy).toSet(), hasLength(1));
    for (var i = 1; i < spots.length; i++) {
      expect(spots[i].dx, greaterThan(spots[i - 1].dx));
    }
    calls.missedCount.value = 12;
    await tester.pump();
    expect(find.text('9+'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
