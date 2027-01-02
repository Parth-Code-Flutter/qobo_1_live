/// ZEGOCLOUD credentials — separate console projects per feature group.
///
/// Keep this file in sync with `docs/zego_config.env.example` and backend
/// token/signing configuration so mobile and API responses never mix AppIDs.
class ZegoConfig {
  ZegoConfig._();

  // ---------------------------------------------------------------------------
  // Live streaming — Go Live tab / standalone live audience flow.
  //
  // These values are only fallbacks. The live broadcast screen now prefers the
  // `zegoStreaming.appId/appSign` values returned by the backend join/create
  // APIs so host and audience always open the same Zego project.
  // ---------------------------------------------------------------------------

  static const int liveAppId = 711217285;
  static const String liveAppSign =
      'bfff6e1d2bf43b1e3d186a16b9d26263529fa4c04e0f459bc5c6a6256f86ed33';

  static const bool useSignalingPlugin = false;

  // ---------------------------------------------------------------------------
  // Audio/video rooms — room seats, group voice rooms, group video rooms.
  // ---------------------------------------------------------------------------

  static const int roomAppId = 982341639;
  static const String roomAppSign =
      '5ac97f816b8c4d899984a021f7758588c0bc68b88f9a0e15016490a642b03f60';

  // ---------------------------------------------------------------------------
  // One-to-one voice/video calling — chat phone / video call flow.
  // ---------------------------------------------------------------------------

  static const int callAppId = 1188339553;
  static const String callAppSign =
      '6370c763a877c7bd5b0c9978a0cdcffb56e72f1991c0f0d627d5d9a787418bcd';

  static const bool callEnabled = true;

  @Deprecated('Use ZegoConfig.callEnabled')
  static const bool voiceCallEnabled = callEnabled;

  // ---------------------------------------------------------------------------
  // Back-compat aliases (live streaming)
  // ---------------------------------------------------------------------------

  @Deprecated('Use ZegoConfig.liveAppId for live streaming')
  static const int appId = liveAppId;

  @Deprecated('Use ZegoConfig.liveAppSign for live streaming')
  static const String appSign = liveAppSign;
}
