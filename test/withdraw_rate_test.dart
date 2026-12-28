import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/wallet/controllers/wallet_controller.dart';
import 'package:qobo_one_live/app/user_flow/wallet/views/wallet_view.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';
import 'package:qobo_one_live/utils/local_storage/controllers/local_storage_controller.dart';
import 'package:responsive_sizer/responsive_sizer.dart';

typedef _Json = Map<String, dynamic>;

class _Economy extends EconomyRepo {
  @override
  Future<_Json?> getWalletBalances({bool isShowLoader = false}) async => {
    'statusCode': 1,
    'data': {'coins': 95670, 'diamonds': 0},
  };

  @override
  Future<_Json?> getWithdrawConfig({bool isShowLoader = false}) async => {
    'statusCode': 1,
    'data': {
      'allowedTiers': [10, 50, 100, 200, 300, 400],
      'maxLimit': 10000,
      'isEligibleThisWeek': true,
      'userBalance': 95670,
      'currencySymbol': r'$',
    },
  };

  @override
  Future<_Json?> getWithdrawHistory({bool isShowLoader = false}) async => {
    'statusCode': 1,
    'data': <dynamic>[],
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (_) async => null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('razorpay_flutter'),
          (_) async => null,
        );
    LocalStorage.ensureRegistered();
  });
  tearDown(Get.reset);

  for (final width in [320.0, 390.0]) {
    testWidgets('withdraw shows the rate on a $width wide phone', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      Get.put(WalletController(economyRepo: _Economy()));
      await tester.pumpWidget(
        ResponsiveSizer(
          builder: (_, _, _) => ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => const GetMaterialApp(
              home: WalletView(openWithdrawOnLoad: true),
            ),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      // Once on the page and once on the sheet over it.
      expect(find.text(r'25,000 coins = $1'), findsNWidgets(2));
      expect(find.text(r'95,670 coins = $3.83'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      // PICTURE
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
