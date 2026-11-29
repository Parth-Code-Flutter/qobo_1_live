import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:toastification/toastification.dart';
import 'package:qobo_one_live/app/user_flow/backpack/controllers/backpack_controller.dart';
import 'package:qobo_one_live/repo/background/background_repo.dart';
import 'package:qobo_one_live/repo/frame/frame_repo.dart';
import 'package:qobo_one_live/repo/user/user_repo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
  });

  tearDown(Get.reset);

  testWidgets('loads and equips purchased avatar frames from my-backpack', (
    tester,
  ) async {
    await _pumpHost(tester);
    final frameRepo = _FakeFrameRepo();
    final controller = BackpackController(
      userRepo: _FakeUserRepo(),
      frameRepo: frameRepo,
      backgroundRepo: _FakeBackgroundRepo(),
    );

    await controller.fetchBackpack();

    final frame = controller.mockItems[2]!.single;
    expect(frame['id'], 'backpack-1');
    expect(frame['name'], 'Rose Love Frame');
    expect(frame['svgaUrl'], 'https://cdn.example.com/rose-love.svga');
    expect(frame['imageUrl'], 'https://cdn.example.com/rose-love.png');
    expect(controller.equippedFrame.value, isNull);

    await controller.equipItem(2, frame);
    await tester.pump();

    expect(frameRepo.lastBackpackItemId, 'backpack-1');
    expect(frameRepo.lastEquipValue, isTrue);
    expect(controller.equippedFrame.value, 'backpack-1');
    expect(controller.equippedFrameName.value, 'Rose Love Frame');

    // Let the success snackbar finish so GetX leaves no pending timers.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'expired frames are never active and Equip does not call the API',
    (tester) async {
      await _pumpHost(tester);
      final frameRepo = _FakeFrameRepo()..expired = true;
      final controller = BackpackController(
        userRepo: _FakeUserRepo(),
        frameRepo: frameRepo,
        backgroundRepo: _FakeBackgroundRepo(),
      );

      await controller.fetchBackpack();

      final frame = controller.mockItems[2]!.single;
      expect(frame['isExpired'], isTrue);
      expect(frame['isEquipped'], isFalse);
      expect(frame['description'], startsWith('Expired'));
      expect(controller.equippedFrame.value, isNull);

      await controller.equipItem(2, frame);
      await tester.pump();

      expect(frameRepo.equipCalls, 0);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('expired equip error refreshes the backpack list', (
    tester,
  ) async {
    await _pumpHost(tester);
    final frameRepo = _FakeFrameRepo()..equipError = 'This frame has expired';
    final controller = BackpackController(
      userRepo: _FakeUserRepo(),
      frameRepo: frameRepo,
      backgroundRepo: _FakeBackgroundRepo(),
    );

    await controller.fetchBackpack();
    final fetchesBefore = frameRepo.backpackFetches;
    // The row looked active when tapped; the server says it has expired.
    frameRepo.expired = true;

    await controller.equipItem(2, controller.mockItems[2]!.single);
    await tester.pump();

    expect(frameRepo.equipCalls, 1);
    expect(frameRepo.backpackFetches, greaterThan(fetchesBefore));
    expect(controller.mockItems[2]!.single['isExpired'], isTrue);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}

Future<void> _pumpHost(WidgetTester tester) {
  return tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => const ToastificationWrapper(
        child: GetMaterialApp(home: Scaffold(body: SizedBox.shrink())),
      ),
    ),
  );
}

class _FakeBackgroundRepo extends BackgroundRepo {
  @override
  Future<Map<String, dynamic>?> getMyBackpack({
    bool isShowLoader = true,
  }) async {
    return <String, dynamic>{'statusCode': 200, 'data': []};
  }
}

class _FakeUserRepo extends UserRepo {
  @override
  Future<Map<String, dynamic>?> getBackpack({bool isShowLoader = true}) async {
    return <String, dynamic>{'statusCode': 200, 'data': <String, dynamic>{}};
  }
}

class _FakeFrameRepo extends FrameRepo {
  bool isEquipped = false;
  bool expired = false;
  String? equipError;
  int equipCalls = 0;
  int backpackFetches = 0;
  String? lastBackpackItemId;
  bool? lastEquipValue;

  @override
  Future<Map<String, dynamic>?> getMyBackpack({
    FrameCatalogType? type,
    bool isShowLoader = true,
  }) async {
    backpackFetches++;
    if (type == FrameCatalogType.entry) {
      return <String, dynamic>{'statusCode': 200, 'data': []};
    }
    return <String, dynamic>{
      'statusCode': 200,
      'data': [
        {
          'id': 'backpack-1',
          'itemId': 'frame-1',
          'isEquipped': isEquipped && !expired,
          'isExpired': expired,
          'expiresAt': '2026-08-14T00:00:00.000Z',
          'frameDetails': {
            'id': 'frame-1',
            'name': 'Rose Love Frame',
            'animationUrl': 'https://cdn.example.com/rose-love.svga',
            'image': 'https://cdn.example.com/rose-love.png',
          },
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>?> equipFrame({
    required String backpackItemId,
    required bool equip,
    bool isShowLoader = true,
  }) async {
    equipCalls++;
    lastBackpackItemId = backpackItemId;
    lastEquipValue = equip;
    final error = equipError;
    if (error != null) {
      return <String, dynamic>{'statusCode': 0, 'message': error};
    }
    isEquipped = equip;
    return <String, dynamic>{'statusCode': 200};
  }
}
