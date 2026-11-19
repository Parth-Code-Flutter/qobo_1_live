import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/services/firebase/android_update_gate.dart';

void main() {
  test('offline uses activated minimum or zero default', () async {
    Future<void> offline() async => throw StateError('offline');
    expect(await checkMinimumBuild(24, () => 25, offline), isTrue);
    expect(await checkMinimumBuild(24, () => 0, offline), isFalse);
    expect(await checkMinimumBuild(25, () => 25, () async {}), isFalse);
  });

  testWidgets('cancel keeps app blocked and rollback permits entry', (
    tester,
  ) async {
    var required = true;
    var starts = 0;
    var updates = 0;
    await tester.pumpWidget(
      AndroidUpdateGate(
        check: () async => required,
        update: () async {
          updates++;
        },
        onAllowed: () async {
          starts++;
        },
      ),
    );
    await tester.tapAt(const Offset(4, 4));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(starts, 0);
    expect(updates, 0);
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(updates, 1);
    expect(starts, 0);
    required = false;
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(starts, 1);
    expect(updates, 1);
  });
  test('new minimum and rollback replace cached policy', () async {
    var minimum = 0;
    expect(
      await checkMinimumBuild(23, () => minimum, () async {
        minimum = 24;
      }),
      isTrue,
    );
    expect(
      await checkMinimumBuild(23, () => minimum, () async {
        minimum = 0;
      }),
      isFalse,
    );
    expect(await checkMinimumBuild(25, () => 24, () async {}), isFalse);
  });

  testWidgets('failed update is retryable and concurrent taps are ignored', (
    tester,
  ) async {
    final pending = Completer<void>();
    var attempts = 0;
    var starts = 0;
    await tester.pumpWidget(
      AndroidUpdateGate(
        check: () async => true,
        update: () {
          attempts++;
          return pending.future;
        },
        onAllowed: () async {
          starts++;
        },
      ),
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    expect(attempts, 1);
    pending.completeError(StateError('Play unavailable'));
    await tester.pump();
    expect(
      find.text('Unable to finish the update. Please try again.'),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
    expect(starts, 0);
  });

  testWidgets('allowed startup runs once across resume and repeated taps', (
    tester,
  ) async {
    var starts = 0;
    await tester.pumpWidget(
      AndroidUpdateGate(
        check: () async => false,
        update: () async {},
        onAllowed: () async {
          starts++;
        },
      ),
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(starts, 1);
  });
}
