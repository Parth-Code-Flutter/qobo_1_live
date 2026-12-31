import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:qobo_one_live/utils/zego_engine_utils.dart';

/// A live stream or room that stays open underneath a one-to-one call.
///
/// The app has one Zego engine. The call takes it, so the screen below has to
/// let go of it, and connect again when the call is over.
mixin PausesForCall<T extends StatefulWidget> on State<T> {
  StreamSubscription<bool>? _callSub;

  /// The engine is about to close for a call.
  void onCallTookEngine();

  /// The call is over and the engine is free.
  void onCallReturnedEngine();

  @override
  void initState() {
    super.initState();
    _callSub = ZegoEngineUtils.callHoldsEngineChanges.listen((held) {
      if (!mounted) return;
      held ? onCallTookEngine() : onCallReturnedEngine();
    });
  }

  @override
  void dispose() {
    unawaited(_callSub?.cancel());
    super.dispose();
  }
}
