/// How many seconds before the PK clock reaches 00:00 the winner is revealed
/// (gifts and chat lock and the result shows).
///
/// Always 30 s early, whatever the length. Never more than half the battle, so
/// a short battle still gets a fair fight. Unknown durations reveal at 00:00.
int pkWinnerRevealLeadSec(int durationSec) {
  if (durationSec <= 0) return 0;
  const lead = 30;
  return lead > durationSec ~/ 2 ? durationSec ~/ 2 : lead;
}

/// Whether the on-screen PK clock should reveal a winner now.
///
/// [battleOnScreen] is true while the PK stage is up, including the starting
/// stage. Auto-end used to run only in the battling stage, so a clock that
/// reached 00:00 stayed up until the host tapped End PK.
///
/// [clockHasRun] is true after the timer has shown time above zero, so a
/// brand-new session that arrives with 0 seconds does not end immediately.
bool pkBattleClockShouldFinish({
  required bool battleOnScreen,
  required int remainingSeconds,
  required bool clockHasRun,
  required bool alreadyHandled,
  int earlyFinishBufferSec = 5,
}) {
  if (alreadyHandled || !clockHasRun || !battleOnScreen) return false;
  return remainingSeconds <= earlyFinishBufferSec;
}
