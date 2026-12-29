import 'package:zego_uikit/zego_uikit.dart';

/// A one-to-one call that could not open its Zego room.
///
/// Zego sends every small notice through the same error stream (a refused
/// device call, an unsent message). Only a failed join stops a call. Its text
/// also ends with a link to help page "5548", which reads like an error code,
/// so the real code is taken out of it.
class ZegoCallJoinError {
  const ZegoCallJoinError(this.code);

  final int code;

  /// Null when [error] is not a failed join.
  static ZegoCallJoinError? from(Object error) {
    if (error is! ZegoUIKitError ||
        error.code != ZegoUIKitErrorCode.roomLoginError) {
      return null;
    }
    final match = RegExp(r'error:\s*(-?\d+)').firstMatch(error.message);
    return ZegoCallJoinError(int.tryParse(match?.group(1) ?? '') ?? error.code);
  }

  String get message => '$_reason (code $code)';

  String get _reason => switch (code) {
    1002030 || 1002031 || 1002051 || 1002052 || 1002053 =>
      'Could not connect the call. Check your internet and try again.',
    1002034 || 1002035 || 1002037 =>
      'Too many calls right now. Please try again in a moment.',
    1001004 || 1001005 || 1002033 || 1002067 || (>= 1002074 && <= 1002080) =>
      'Calling is not available right now. Please contact support.',
    _ => 'Could not connect the call. Please try again.',
  };
}
