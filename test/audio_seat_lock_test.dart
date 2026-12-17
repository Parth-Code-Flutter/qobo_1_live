import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/utils/audio_seat_lock.dart';

void main() {
  test('listed seats lock, and the host seat stays open', () {
    expect(
      audioSeatIsLocked(seatNo: 2, lockAll: false, lockedSeats: const [2, 3]),
      isTrue,
    );
    expect(
      audioSeatIsLocked(seatNo: 4, lockAll: false, lockedSeats: const [2, 3]),
      isFalse,
    );
    expect(
      audioSeatIsLocked(seatNo: 1, lockAll: false, lockedSeats: const [1, 2]),
      isFalse,
    );
  });

  test('lock all closes every seat, including the host seat', () {
    expect(
      audioSeatIsLocked(seatNo: 1, lockAll: true, lockedSeats: const []),
      isTrue,
    );
    expect(
      audioSeatIsLocked(seatNo: 6, lockAll: true, lockedSeats: const []),
      isTrue,
    );
  });

  test('a seat fetch can mark one guest seat locked', () {
    expect(
      audioSeatIsLocked(
        seatNo: 5,
        lockAll: false,
        lockedSeats: const [],
        apiLocked: true,
      ),
      isTrue,
    );
    expect(
      audioSeatIsLocked(
        seatNo: 1,
        lockAll: false,
        lockedSeats: const [],
        apiLocked: true,
      ),
      isFalse,
    );
  });
}
