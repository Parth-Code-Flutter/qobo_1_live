# Lucky gifts: what we need from the backend

29 December 2026. Base URL `https://api.qobo1live.in`

## Status now (checked on the live server, 29 December, 16:58)

Done, thank you:

- `winRate` is 40 on gifts "1", "2", "4", "5" and 100 on gift "3".
- All five gifts have an `.svga`. All five download and play in the app.

### Please fix: the animations do not match the gifts

| Gift | Picture | Animation it plays now |
|---|---|---|
| "1" | Hukka gift box | `lucky_a.svga`: a plain blue ring |
| "2" | Treasure chest | `lucky_b.svga`: a "VIP 5" profile frame |
| "3" | Crown in a box | `lucky_c.svga`: a Ferris wheel with hearts |
| "4" | Blue "Lucky Gift" box | `lucky_d.svga`: a black car and a bull |
| "5" | "Lucky Gift" mystery box | `lucky_e.svga`: a red sports car |

Please upload an animation that matches each gift. Gift "2" is the most urgent:
a user who sends a treasure chest shows everyone a "VIP 5" frame.
`lucky_d.svga` (2.3 MB) and `lucky_e.svga` (3 MB) are large. Under 1 MB loads
faster on mobile data.

### Still needed

- The four real send replies (section 1).
- The four answers in section 3.
- The current value of `lucky_gift_max_daily_wins`. If it is still 2, a tester
  stops winning after 2 wins in a day.
- Gift "3" pays out on every 4th tap. Set its `winRate` to the final value
  before the public release.

The sections below are the original request, written before your changes.

## What we checked on the live server

- `GET /api/gifts/lucky`: works. 5 active gifts, price 10, all pictures and sounds load.
- `POST /api/gifts/lucky/send`: exists, and answers 401 without a login.
- We have **not** checked a real signed-in send. Points 1 to 3 need your logs.

## 1. Test a real send and send us the reply (most important)

Use a user with at least 100 diamonds (the recharge balance), in each of: audio
room, video room, live stream, PK battle.

```bash
curl -sS -i -X POST 'https://api.qobo1live.in/api/gifts/lucky/send' \
  -H 'Authorization: Bearer <TOKEN>' \
  -H 'Content-Type: application/json' \
  -d '{
    "gift_id": "b0dbfe20-437f-49e1-88ff-9199751974fc",
    "quantity": 1,
    "combo": 1,
    "comboCount": 1,
    "continueTap": false,
    "clientGiftId": "<NEW UUID FOR EACH TAP>",
    "host_id": "<HOST USER ID>",
    "channel_id": "<ROOM ID, OR ls_... FOR A LIVE STREAM>"
  }'
```

Please send us the four full replies, plus any 4xx or 5xx for this address in
your server logs from the last few days.

The app needs: `success: true` or `statusCode: 1`, a `data` object,
`data.userCoins` (diamonds left), `data.combo`, `data.luckyRewardTriggered`,
`data.luckyRewardCoins`. In PK also `data.pkBattle`.

## 2. Winning is very rare with the current settings

Your guide says: a win is only possible when the combo reaches `luckyThreshold`
(4, 5 or 7 on the live gifts), then only 15% of the time, and at most 2 wins per
user per day. `winRate` is still `null` on all five gifts, so the 15% applies.

With a threshold of 5 that is about 33 sends for one win on average. Users see this as
"Lucky is not working".

Please set `winRate` for each gift, and `lucky_gift_max_daily_wins`, to the
values the client chooses. For testing, set `winRate` to 100 on one gift so a win
can be seen every time.

## 3. Please confirm

1. How many seconds may pass between two taps before the combo restarts on the
   server? The app restarts it after 2 seconds.
2. Which value wins when they differ: the app's `combo`, or the server's count?
3. May a host send a Lucky gift in their own room, where `host_id` is their own
   id? If not, what message is returned?
4. `lucky_gift_reward` is sent to everyone in the room on a win, for audio
   rooms, video rooms, live streams and both PK rooms.

## 4. Animations

Gifts 1, 2, 4 and 5 have an empty `animationUrl`. Gift 3 has a still picture
(`lucky_a.png`). Please upload a real `.svga` for each. Until then the app shows
the gift's picture.
