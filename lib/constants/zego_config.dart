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

  static const int liveAppId = 837849108;
  static const String liveAppSign =
      'd2ac2978a37b60f29efb56764b43b8bb3f99232dca8e089345d96760c18ea56a';

  static const bool useSignalingPlugin = false;

  // ---------------------------------------------------------------------------
  // Audio/video rooms — room seats, group voice rooms, group video rooms.
  // ---------------------------------------------------------------------------

  static const int roomAppId = 1803285487;
  static const String roomAppSign =
      'e902c8d48a4073b263aad2dff9d932013eb11a5443c9e39b7a399bc3210c61f1';

  // ---------------------------------------------------------------------------
  // One-to-one voice/video calling — chat phone / video call flow.
  // ---------------------------------------------------------------------------

  static const int callAppId = 1631498880;
  static const String callAppSign =
      '5450f002bb370710149e07e07e85e35b78dfaa3f2111de4b4be8547a55b1cb82';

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
