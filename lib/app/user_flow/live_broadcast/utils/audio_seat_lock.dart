/// Voice-room seat lock rules shared by the API payload and socket events.
///
/// Seat 1 is the host seat. A single lock, or a seat listed in [lockedSeats],
/// never locks it. Only [lockAll] does.
bool audioSeatIsLocked({
  required int seatNo,
  required bool lockAll,
  required Iterable<int> lockedSeats,
  bool apiLocked = false,
}) {
  if (seatNo <= 1) return lockAll;
  if (lockAll) return true;
  if (apiLocked) return true;
  for (final locked in lockedSeats) {
    if (locked == seatNo) return true;
  }
  return false;
}
