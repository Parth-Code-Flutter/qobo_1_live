import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/repo/room/room_repo.dart';
import 'package:qobo_one_live/routes/app_pages.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:toastification/toastification.dart';

/// Stands in for the server: what `/seats` says, and which exit was called.
class _Rooms extends RoomRepo {
  Map<String, dynamic> seats = _seats();
  final calls = <String>[];
  bool accepts = true;
  VoidCallback? beforeReply;

  Map<String, dynamic> _reply(String call) {
    calls.add(call);
    beforeReply?.call();
    return accepts
        ? {'statusCode': 1}
        : {'statusCode': 0, 'message': 'No admin is in the room.'};
  }

  @override
  Future<Map<String, dynamic>?> getRoomSeats({
    required String roomId,
    bool isShowLoader = false,
  }) async => {'statusCode': 1, 'data': seats};

  @override
  Future<Map<String, dynamic>?> endRoom({
    required String roomId,
    bool isShowLoader = false,
  }) async => _reply('end');

  @override
  Future<Map<String, dynamic>?> leaveRoom({
    required String roomId,
    bool isShowLoader = false,
  }) async => _reply('leave');

  @override
  Future<Map<String, dynamic>?> leaveRoomToAdmin({
    required String roomId,
    bool isShowLoader = true,
  }) async => _reply('leave to admin');

  @override
  Future<Map<String, dynamic>?> joinRoom({
    required String roomId,
    String? password,
    String? invitationId,
    String? joinRequestId,
    String? sessionType,
    bool isShowLoader = true,
  }) async => _reply('join');

  @override
  Future<Map<String, dynamic>?> listSeatRequests({
    required String roomId,
    bool isShowLoader = false,
  }) async {
    calls.add('seat requests');
    return {'statusCode': 1, 'data': []};
  }
}

Map<String, dynamic> _seats({
  bool? supported = true,
  bool hostPresent = true,
  List<String> admins = const ['asha'],
  bool? iAmHost,
  String status = 'active',
}) => {
  'seats': [
    if (hostPresent)
      {'seatNo': 1, 'userId': 'priya', 'name': 'Priya', 'role': 'host'}
    else
      {'seatNo': 1, 'userId': null, 'name': null, 'role': 'empty'},
    {
      'seatNo': 2,
      'userId': 'asha',
      'name': 'Asha',
      'role': 'speaker',
      'isAdmin': admins.contains('asha'),
    },
    {'seatNo': 3, 'userId': 'ravi', 'name': 'Ravi', 'role': 'speaker'},
  ],
  'room': {'status': status},
  'hostPresent': hostPresent,
  if (supported != null) 'adminCanRunRoom': supported,
  'adminIds': admins,
  if (iAmHost != null) 'currentUserIsHost': iAmHost,
};

void main() {
  late _Rooms rooms;
  late LiveBroadcastController live;

  Future<void> enter(
    WidgetTester tester,
    String userId, {
    bool isHost = false,
    String roomType = 'AUDIO',
  }) async {
    for (final name in [
      'plugins.it_nomads.com/flutter_secure_storage',
      'dev.fluttercommunity.plus/connectivity',
      'plugins.flutter.io/path_provider',
    ]) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
    }
    final session = Get.put(UserSessionController(), permanent: true);
    await session.saveProfile({'id': userId, 'name': userId});
    await tester.pumpWidget(
      ToastificationWrapper(
        child: ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) =>
              GetMaterialApp(
                home: const Scaffold(body: Text('home')),
                getPages: [
                  GetPage(
                    name: Routes.LIVE_BROADCAST,
                    page: () => const Scaffold(body: Text('room')),
                  ),
                ],
              ),
        ),
      ),
    );
    final arguments = {
      'isHost': isHost,
      'roomType': roomType,
      'roomData': {
        'type': roomType.toLowerCase(),
        'room_id': 'room-1',
        'zegoLiveId': 'room_1',
        'hostId': 'priya',
        'hostName': 'Priya',
      },
    };
    live = LiveBroadcastController(roomRepo: rooms);
    Get.toNamed<void>(Routes.LIVE_BROADCAST, arguments: arguments);
    Get.put(live);
    expect(live.isAudioVideoRoom, isTrue);
    await tester.pump(const Duration(seconds: 1));
    await live.loadAudioRoomSeats();
    await tester.pump(const Duration(seconds: 1));
    rooms.calls.clear();
  }

  Future<void> room(WidgetTester tester, Future<void> Function() body) async {
    rooms = _Rooms();
    await http.runWithClient(
      body,
      () => MockClient((_) async => http.Response('{"success":false}', 403)),
    );
    await Get.delete<LiveBroadcastController>(force: true);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
    Get.reset();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> exit(WidgetTester tester) async {
    live.leaveRoom();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the host leaves and the room is not ended', (tester) async {
    await room(tester, () async {
      await enter(tester, 'priya', isHost: true);
      await exit(tester);
      await tap(tester, 'Leave Room');
      expect(rooms.calls, contains('leave to admin'));
      expect(rooms.calls, isNot(contains('end')));
      expect(live.canProcessGroupCallEnd, isTrue);
      expect(find.text('home'), findsOneWidget);
    });
  });

  testWidgets('the host can still end the room for everyone', (tester) async {
    await room(tester, () async {
      await enter(tester, 'priya', isHost: true);
      live.confirmEndRoom();
      await tester.pump(const Duration(seconds: 1));
      await tap(tester, 'End Room');
      expect(rooms.calls, contains('end'));
      expect(rooms.calls, isNot(contains('leave to admin')));
      expect(find.text('home'), findsOneWidget);
    });
  });

  testWidgets('a refused leave keeps the host in the room', (tester) async {
    await room(tester, () async {
      await enter(tester, 'priya', isHost: true);
      rooms.accepts = false;
      await exit(tester);
      await tap(tester, 'Leave Room');
      expect(find.text('room'), findsOneWidget);
      expect(live.canProcessGroupCallEnd, isFalse);
      expect(rooms.calls, isNot(contains('end')));
    });
  });

  for (final (name, seats, type) in [
    ('without an admin', _seats(admins: const []), 'AUDIO'),
    ('on an older server', _seats(supported: null), 'AUDIO'),
    ('in a video room', _seats(), 'VIDEO'),
  ]) {
    testWidgets('$name the host gets the same dialog as before', (
      tester,
    ) async {
      await room(tester, () async {
        rooms.seats = seats;
        await enter(tester, 'priya', isHost: true, roomType: type);
        await exit(tester);
        expect(find.text('Leave Room'), findsNothing);
        await tap(tester, 'End Room');
        expect(rooms.calls, contains('end'));
      });
    });
  }

  testWidgets('the only admin closes the room when the host is away', (
    tester,
  ) async {
    await room(tester, () async {
      await enter(tester, 'asha');
      expect(live.isActingHost, isFalse);
      expect(live.staysWhenAlone, isTrue);

      rooms.seats = _seats(hostPresent: false);
      await live.loadAudioRoomSeats();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('room'), findsOneWidget, reason: 'the room stays');
      expect(live.isActingHost, isTrue);
      expect(rooms.calls, contains('seat requests'));

      await exit(tester);
      expect(find.text('Leave Room'), findsNothing);
      await tap(tester, 'End Room');
      expect(rooms.calls, contains('end'));
      expect(find.text('home'), findsOneWidget);
    });
  });

  testWidgets('one of two admins can leave without closing', (tester) async {
    await room(tester, () async {
      rooms.seats = _seats(hostPresent: false, admins: ['asha', 'ravi']);
      await enter(tester, 'asha');
      await exit(tester);
      await tap(tester, 'Leave Room');
      expect(rooms.calls, contains('leave'));
      expect(rooms.calls, isNot(contains('end')));
      expect(find.text('home'), findsOneWidget);
    });
  });

  testWidgets('an admin on the floor also runs the room', (tester) async {
    await room(tester, () async {
      rooms.seats = _seats(hostPresent: false, admins: ['meena'])
        ..['isInRoom'] = true;
      await enter(tester, 'meena');
      expect(live.isActingHost, isTrue);
    });
  });

  testWidgets('admins and guests leave as before while the host is here', (
    tester,
  ) async {
    for (final user in ['asha', 'ravi']) {
      await room(tester, () async {
        await enter(tester, user);
        await exit(tester);
        expect(rooms.calls, ['leave']);
        expect(find.text('home'), findsOneWidget);
      });
    }
  });

  testWidgets('a guest leaves without a question when the host is away', (
    tester,
  ) async {
    await room(tester, () async {
      rooms.seats = _seats(hostPresent: false);
      await enter(tester, 'ravi');
      expect(live.isActingHost, isFalse);
      await exit(tester);
      expect(rooms.calls, ['leave']);
    });
  });

  testWidgets('the host comes back from the room list as host', (tester) async {
    await room(tester, () async {
      rooms.seats = _seats(iAmHost: true);
      await enter(tester, 'priya');
      expect(live.isHost.value, isTrue);
      expect(live.hostAway.value, isFalse);
    });
  });

  testWidgets('a host the server marked as away joins again, once', (
    tester,
  ) async {
    await room(tester, () async {
      rooms.seats = _seats(iAmHost: true);
      await enter(tester, 'priya');
      expect(rooms.calls, isNot(contains('join')));
      rooms.seats = _seats(iAmHost: true, hostPresent: false);
      await live.loadAudioRoomSeats();
      await live.loadAudioRoomSeats();
      await tester.pump();
      expect(rooms.calls.where((c) => c == 'join'), hasLength(1));
      expect(live.isHost.value, isTrue);
    });
  });

  testWidgets('a guest is sent out once when the room has ended', (
    tester,
  ) async {
    await room(tester, () async {
      await enter(tester, 'ravi');
      rooms.seats = _seats(hostPresent: false, status: 'ended');
      live.loadAudioRoomSeats();
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('This room has ended.'), findsOneWidget);
      await tap(tester, 'OK');
      expect(find.text('home'), findsOneWidget);
    });
  });

  testWidgets('a close event before the reply does not close two pages', (
    tester,
  ) async {
    await room(tester, () async {
      rooms.seats = _seats(hostPresent: false);
      await enter(tester, 'asha');
      rooms.beforeReply = () =>
          live.forceClosedByPortal(reason: 'Ended by Asha', showDialog: false);
      await exit(tester);
      await tap(tester, 'End Room');
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('home'), findsOneWidget);
    });
  });
}
