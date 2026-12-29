import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/lucky_preview_sheet.dart';
import 'package:qobo_one_live/services/gifts/lucky_gift_session.dart';

class _Repo extends LuckyGiftRepo {
  Map<String, dynamic>? reply;
  final ids = <Object?>[];

  @override
  Future<Map<String, dynamic>?> catalog() async => {
    'statusCode': 1,
    'data': [
      {'id': 'a', 'name': 'Heart', 'price': 10, 'luckyThreshold': 5},
    ],
  };

  @override
  Future<Map<String, dynamic>?> send(
    Map<String, dynamic> body,
    String token,
  ) async {
    ids.add(body['clientGiftId']);
    return reply;
  }
}

void main() {
  testWidgets('Lucky still works after a failed send and a reopened sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _Repo();
    var sent = 0;
    final session = LuckyGiftSession(
      repo: repo,
      token: 't',
      isOwner: () => true,
      onSuccess: (_, _, _) => sent++,
    );
    addTearDown(session.dispose);

    Future<void> open() async {
      await tester.pumpWidget(const SizedBox());
      await session.load();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: LuckyPreviewSheet(
                session: session,
                onSelected: (gift, _) => session.tap(gift, host: 'h'),
              ),
            ),
          ),
        ),
      );
    }

    await open();
    await tester.tap(find.text('Heart'));
    await tester.pump();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect((sent, session.needsRetry), (0, true));

    await open();
    expect(find.text('Send'), findsNothing);
    repo.reply = {'statusCode': 1, 'data': <String, dynamic>{}};
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect((sent, session.needsRetry), (1, false));
    expect(repo.ids.toSet().length, 1, reason: 'charged once');

    await tester.tap(find.text('Heart'));
    await tester.pump();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(sent, 2);
    expect(repo.ids.toSet().length, 2);
  });
}
