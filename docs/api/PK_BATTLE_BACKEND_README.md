# PK Battle: backend checks and fixes

For the Qobo One Live backend team. You can give this whole file to an AI
assistant working in the backend repository.

## Instructions for the AI assistant

1. Read the backend PK code first: routes, socket events, battle timer, gift
   scoring.
2. For each requirement below (R1 to R8), report **already correct**,
   **needs change**, or **cannot tell**, with the file and line.
3. Fix only what needs a change. Keep existing field names and event names,
   because app versions already on phones use them. Adding fields is safe.
4. Add tests for the checklist at the end.

**What the mobile team knows.** On 24 December 2026 the PK routes on
`https://api.qobo1live.in` answered `401` without a login, so they exist. The
mobile team has not checked logged-in replies or socket messages against the
live server. The requirements below say what the app needs. They are not a list
of proven backend bugs.

## How the app uses the backend

| Term | Meaning |
|---|---|
| Host | One of the two people in the battle |
| Viewer | Anyone else in either host's audio room, video room or live stream |
| `pkId` / `battle_id` | The battle id |
| Side A / Side B | The two teams in the `/api/v1/pk` API |
| room1 / room2 | The two teams in the older `/api/pk` API |

Both APIs are in use:

| Step | Request |
|---|---|
| Invite | `POST /api/v1/pk/invitations`, then `POST /api/pk/send-request` if that fails |
| Accept | `POST /api/v1/pk/invitations/{id}/accept` |
| Viewer looks for a battle, every 5 s | `GET /api/pk/active?room_id={roomId}` |
| Load and refresh the battle, every 5 s | `GET /api/v1/pk/{pkId}`; if refused, `GET /api/pk/active` |
| Gift list | `GET /api/v1/pk/gifts` |
| Send a gift | `POST /api/v1/pk/{pkId}/gifts`; see R3 for the second route |
| Result | `GET /api/v1/pk/{pkId}/result` |
| Host ends early | `POST /api/v1/pk/{pkId}/leave`, or `POST /api/pk/end` |

**Winner timing in the app:** the winner shows **30 seconds before** the battle
time ends. For battles under 1 minute it shows at half time. From that moment
the app blocks PK gifts and chat, shows the winner for 7 seconds, then returns
everyone to their own room.

---

## R1. Viewers must be able to find and read a battle

Priority: **high**

- `GET /api/pk/active?room_id=` must return the running battle to **any
  logged-in user**, for **either** room, however the battle was started. This
  includes battles created through `/api/v1/pk/invitations`.
- It must work for audio rooms, video rooms and live streams. For a live stream
  the app may send the backend room id or the live stream id (`ls_...`). Please
  accept both.
- `GET /api/v1/pk/{pkId}` must also work for viewers, not only the two hosts.
- The id from `/api/pk/active` must be the same id used by `/api/v1/pk/{pkId}`.

Needed reply from `GET /api/pk/active`:

```json
{
  "success": true,
  "data": {
    "request": null,
    "battle": {
      "id": "battle-uuid",
      "battle_id": "battle-uuid",
      "room1Id": "room-a-uuid",
      "room2Id": "room-b-uuid",
      "room1Score": 100,
      "room2Score": 80,
      "duration": 120,
      "remainingSeconds": 95,
      "startedAt": "2026-12-24T10:15:00.000Z",
      "endsAt": "2026-12-24T10:17:00.000Z",
      "status": "active",
      "room1": { "room_id": "room-a-uuid", "host_id": "host-a", "host_name": "Host A", "avatar": "https://..." },
      "room2": { "room_id": "room-b-uuid", "host_id": "host-b", "host_name": "Host B", "avatar": "https://..." }
    }
  }
}
```

`host_id` matters: without it the app may be unable to play that host's video or
send them a gift. When no battle is running, return `"battle": null`.

Needed reply from `GET /api/v1/pk/{pkId}`:

```json
{
  "success": true,
  "data": {
    "pkId": "battle-uuid",
    "status": "BATTLE_ACTIVE",
    "durationSec": 120,
    "remainingSec": 95,
    "startsAt": "2026-12-24T10:15:00.000Z",
    "endsAt": "2026-12-24T10:17:00.000Z",
    "serverTime": "2026-12-24T10:15:25.000Z",
    "sideA": {
      "hostId": "host-a", "displayName": "Host A", "avatarUrl": "https://...",
      "roomId": "room-a-uuid", "score": 100, "diamonds": 100, "followerCount": 1200,
      "audienceList": [{ "userId": "u1", "displayName": "Amit", "avatarUrl": "https://..." }],
      "topContributors": [{ "userId": "u1", "displayName": "Amit", "avatarUrl": "https://...", "points": 100 }]
    },
    "sideB": { "...": "same fields as sideA" }
  }
}
```

Status values the app understands: `PENDING`, `MATCHING`, `ACCEPTED`,
`STARTING`, `COUNTDOWN`, `BATTLE_ACTIVE`, `ACTIVE`, `LIVE`, `PUNISHMENT_ROUND`,
`ENDED`, `CANCELLED`, `EXPIRED`. Please send `ENDED` for a finished battle:
older app versions do not understand `COMPLETED` in this reply.

## R2. Socket messages must reach everyone in both rooms

Priority: **high**

Send battle messages to **both rooms' channels**, not only to the two hosts.
Viewers join by emitting `join_room` or `join_live_room` with the room id, the
live stream id or the battle id. Please accept all three as channel names.

| Event | When | Who |
|---|---|---|
| `pk_started` | The battle begins | Everyone in both rooms |
| `pk_score_update` | A gift changes the score | Everyone in both rooms |
| `pk_completed` | The battle ends | Everyone in both rooms |

Event names are case-sensitive. The app also listens for `PK_STARTED`,
`PK_RTC_BRIDGE`, `PK_STATE_TRANSITION`, `PK_SCORE_UPDATE`, `PK_GIFT_RECEIVED`
and `PK_RESULT`. If you already send those, keep sending them, and send them to
both rooms too.

`pk_score_update`:

```json
{
  "battle_id": "battle-uuid",
  "room1Id": "room-a-uuid",
  "room2Id": "room-b-uuid",
  "room1Score": 1250,
  "room2Score": 980,
  "remainingSeconds": 90,
  "lastGift": {
    "transaction_id": "unique-gift-transaction-id",
    "sender_id": "user-id",
    "sender_name": "Amit",
    "sender_avatar": "https://...",
    "receiver_room_id": "room-a-uuid",
    "gift_id": "gift-id",
    "gift_name": "Rose",
    "quantity": 1,
    "coin_value": 100
  }
}
```

- Always include `room1Id` and `room2Id`. The app needs them to know which score
  belongs to which team.
- Send **total** scores, not only the change.
- `coin_value` is the total points of this gift (price x quantity).
- `transaction_id` must be unique for each gift, and the same in
  `PK_GIFT_RECEIVED`, so one gift is not shown twice.

`pk_completed`:

```json
{
  "battleId": "battle-uuid",
  "winnerId": "winning-room-uuid",
  "room1Id": "room-a-uuid",
  "room2Id": "room-b-uuid",
  "room1Score": 12500,
  "room2Score": 15000,
  "status": "completed"
}
```

`winnerId` can be the winning room id or host id. Use `null` for a draw.

## R3. Gifts must work for viewers and be charged once

Priority: **high**

`POST /api/v1/pk/{pkId}/gifts`

```json
{ "giftId": "gift-id", "quantity": 1, "targetSide": "A", "clientRequestId": "unique-id" }
```

Reply:

```json
{
  "success": true,
  "data": {
    "transactionId": "unique-gift-transaction-id",
    "targetSide": "A",
    "pkPoints": 100,
    "scoreA": 1250,
    "scoreB": 980
  }
}
```

- Any viewer in **either** room may gift **either** side. Do not require the
  sender to be a battle participant.
- `targetSide` is always `"A"` or `"B"`, matching `sideA` and `sideB` in R1.
- The same `clientRequestId` must never be charged twice.
- **Never return a failure after charging the user.** When this endpoint says
  the battle, route or gift was not found, or that the sender is not a
  participant, the app sends the gift again through the normal room gift API
  (`POST /api/economy/send-gift`) with a different request id. A failure after
  charging would charge the user twice.
- During a battle, a normal room gift to one of the two hosts must add to that
  host's battle score and send `pk_score_update`. Its reply should include:

```json
{ "success": true, "data": { "pkBattle": { "pkId": "battle-uuid", "scoreA": 1250, "scoreB": 980 } } }
```

- In `GET /api/v1/pk/gifts`, each gift needs `id`, `name`, `iconUrl`,
  `animationUrl`, `soundUrl`, `coinCost` and `pkPointValue`.

## R4. Stop scoring when the app shows the winner

Priority: **high. Please confirm the current behaviour first.**

The app picks the winner from the scores 30 seconds before the end. If the
server counts gifts after that, its saved winner can differ from the winner
users saw.

```
revealLeadSec = min(30, floor(durationSec / 2))
scoringEndsAt = endsAt - revealLeadSec
```

- Gifts taken **after** `scoringEndsAt` must not change the PK score or winner.
  Decide this with the server's clock.
- After `scoringEndsAt`, `POST /api/v1/pk/{pkId}/gifts` should refuse without
  charging, with the message `"PK scoring has ended"`.
- A normal room gift in that time still works as a gift, but adds no PK points.
- The saved result, `GET /api/v1/pk/{pkId}/result` and `pk_completed` must all
  use the scores at `scoringEndsAt`.
- **Do not shorten `endsAt`, `remainingSec` or `remainingSeconds`.** They must
  show the full battle time. The app subtracts the 30 seconds itself, so
  shortening them would show the winner too early.

## R5. Clock values must be exact

Priority: **high**

- `durationSec` must be the length the host picked, for example `120` for 2
  minutes. Do not replace it with a default.
- `startsAt` and `endsAt` describe the **battle**, not the short countdown before
  it. `endsAt - startsAt` must equal `durationSec`.
- Send `serverTime` with every session reply. The app uses it when a phone's
  clock is wrong.
- Send dates as UTC ISO 8601 with `Z`, or as epoch milliseconds.
- Both hosts and all viewers must get the same `endsAt`.

## R6. Results must be ready and consistent

Priority: **medium**

`GET /api/v1/pk/{pkId}/result` must work for hosts and viewers:

```json
{
  "success": true,
  "data": {
    "pkId": "battle-uuid",
    "status": "ENDED",
    "winnerSide": "A",
    "winnerId": "host-a",
    "scoreA": 1250,
    "scoreB": 980,
    "durationSec": 120
  }
}
```

- `winnerSide` is `"A"`, `"B"` or `"TIE"`.
- Before the result is final, do not send `0`-`0` or `TIE` as a placeholder.
  Send the current scores and leave the winner empty.
- If a host leaves early, the other host wins, and everyone gets `pk_completed`.

## R7. Close finished battles

Priority: **medium**

- End the battle on the server when its time is over, even if both hosts have
  closed the app.
- After that, `/api/pk/active` must return `"battle": null` for both rooms.
- A room that closes during a battle must end that battle.
- Both hosts must then be able to start a new battle straight away.

## R8. Both hosts' video for viewers

Priority: **medium**

If you send `PK_RTC_BRIDGE`, send it to viewers in both rooms as well. Each host
entry needs the host id, the room id and the exact Zego stream id that host is
publishing. Live streams publish as `stream_{zegoLiveId}_{userId}`. Video rooms
publish as `{roomId}_{userId}_main`.

---

## Test checklist

Use two hosts, one viewer in each room, and a 2-minute battle. Repeat in an audio
room, a video room and a live stream.

- [ ] Both viewers get the battle from `/api/pk/active` within 5 seconds of the
      start, with the same id and both `host_id` values.
- [ ] Both viewers can read `/api/v1/pk/{pkId}`.
- [ ] `durationSec` is 120 and `endsAt - startsAt` is 120 seconds.
- [ ] The viewer in room A gifts side A, then side B. Both succeed and each is
      charged once.
- [ ] After each gift, all four phones receive `pk_score_update` with the same
      totals.
- [ ] Sending the same `clientRequestId` twice charges once.
- [ ] A gift 29 seconds before `endsAt` does not change the score or winner.
- [ ] The result API and `pk_completed` name the same winner and scores.
- [ ] After the end, `/api/pk/active` returns `"battle": null` for both rooms.
- [ ] Both hosts can start a new battle straight away.

## Please send back to the mobile team

1. For R1 to R8: already correct, or changed. Include the release date.
2. One real reply from `GET /api/pk/active` and one from `GET /api/v1/pk/{pkId}`,
   both requested **as a viewer**. Remove tokens and private data.
3. The exact socket events a viewer receives during one battle, in order.
4. Your answers to these questions:
   - Do gifts in the last 30 seconds count towards the score today?
   - Which side is `sideA`: the host who sent the invite, or the one who accepted?
   - Are battles started through `/api/v1/pk/invitations` returned by
     `/api/pk/active`?
