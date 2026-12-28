# PK gifts, Lucky gifts and PK audience: backend changes

Base URL: `https://api.qobo1live.in`. All calls need `Authorization: Bearer <TOKEN>`
unless noted.

"Seen" was read from the live server on 28 December 2026. "Please check" could
not be read without a login.

## 1. A PK gift must count its coin price

**Seen:** in `GET /api/gifts/lucky` all five gifts have `price: 10` but
`pkPointValue: 1`.
**Please check** the same for `GET /api/v1/pk/gifts`: a 300 coin gift with
`pkPointValue: 1` adds only 1 to the battle.

The rule for every gift, normal or Lucky:

```js
const points = gift.price * quantity;   // 300 coins x 2 = 600 points
```

Apply it in:

- `POST /api/v1/pk/{pkId}/gifts`
- `POST /api/economy/send-gift` while a PK is running
- `GET /api/v1/pk/gifts`: `pkPointValue` equal to `coinCost`

Existing rows with `pkPointValue = 1` must be updated too.

The app now shows the coin price on the host's coins and the gift rows. The big
score and the winner come from the server, so they stay wrong until this is live.

## 2. Send a PK gift: `POST /api/v1/pk/{pkId}/gifts`

The PK screen now uses the same gift list as live streams and rooms
(`GET /api/economy/gift-list`), so this API must accept those gift ids.

```json
{
  "giftId": "<id from /api/economy/gift-list>",
  "quantity": 2,
  "targetSide": "B",
  "clientRequestId": "pkg_1798456789000_<userId>_1"
}
```

Reply for a 300 coin gift x2:

```json
{
  "success": true,
  "data": {
    "pkId": "<pkId>",
    "targetSide": "B",
    "scoreA": 1200,
    "scoreB": 600,
    "hostA_earnings": 1200,
    "hostB_earnings": 600
  }
}
```

- Viewers of **both** rooms may send to **either** side.
- `hostA_earnings` / `hostB_earnings` are the coins gifted in this battle before
  the 20% platform fee. The host's wallet gets 80%: 600 coins give 480.
- A refused gift answers 400 or 404 with a clear `message` and takes no money.
  The app then sends it through `/api/economy/send-gift`. It does not do that
  when the message says the balance is too low or the battle has ended.

## 3. Tell both rooms about every PK gift

Send `PK_GIFT_RECEIVED` and `PK_SCORE_UPDATE` to **both** rooms, sender included:

```json
{
  "pkId": "<pkId>",
  "transactionId": "<same id in both events>",
  "targetSide": "B",
  "gift": {
    "id": "<giftId>", "name": "Car", "iconUrl": "https://...",
    "animationUrl": "https://...svga", "soundUrl": "https://...mp3",
    "quantity": 2, "pkPoints": 600
  },
  "sender": { "userId": "<id>", "displayName": "Amit", "avatarUrl": "https://..." }
}
```

`pkPoints` and `coin_value` are the total: price x quantity.

## 4. Extra "default" people in the PK audience

The audience strip is filled from these:

| API or event | Fields |
|---|---|
| `GET /api/v1/pk/{pkId}` | `sideA.audienceList`, `sideB.audienceList`, `sideA.topContributors`, `sideB.topContributors` |
| `GET /api/pk/active?room_id=<roomId>` | finds the running battle |
| `PK_SCORE_UPDATE` | the same lists, when sent |

`audienceList` must hold only people who are in that room **right now**:

- No default, test or seeded users.
- No one who left or lost the connection. Remove them within 10 seconds.
- Neither of the two hosts.
- Each user once, and only on the side of the room they are watching.
- An empty room sends `[]`.

```json
"audienceList": [
  { "userId": "<id>", "displayName": "Amit", "avatarUrl": "https://...", "frameUrl": "" }
]
```

The app now shows exactly who is in the viewer's own room. It cannot see into the
**other** host's room, so extra people there can only be fixed on the server.

## 5. Lucky gifts

### 5.1 Four of five gifts have no animation

**Seen** in `GET /api/gifts/lucky` (answers without a login):

| Gift | `animationUrl` | Result |
|---|---|---|
| 1, 2, 4, 5 | `/uploads/avatars/default_avatar.jpg` | **404, file missing** |
| 3 | `/uploads/gifts/lucky_a.png` | a still picture |

Please upload a real `.svga` file for each gift. If there is none, send
`animationUrl: ""`, never the default profile picture. Until then the app shows
the gift's own picture.

### 5.2 `POST /api/gifts/lucky/send`

This is what the app sends:

```json
{
  "gift_id": "<id>",
  "quantity": 1,
  "combo": 1,
  "comboCount": 1,
  "continueTap": false,
  "clientGiftId": "<new UUID for each tap>",
  "host_id": "<user who gets the gift>",
  "channel_id": "<room id, or ls_... for a live stream>"
}
```

Please test it with `channel_id` for an audio room, a video room, a live stream
and a PK battle. Our October test only covered sending without `channel_id`.

- `channel_id` may be the room UUID or the `ls_...` live id. An unknown one must
  not fail the send.
- `host_id` may be the host of the **other** PK room.
- Money refused: 400 with `message`, for example `Insufficient coins`. Lucky
  spends the wallet's `diamonds`, not `coins`.
- Never answer 500 after charging. The app repeats the call with the same
  `clientGiftId`, which must not charge twice.
- A repeated `clientGiftId` should return the full first reply, with
  `luckyReward` and `userCoins`.
- In a PK battle a Lucky gift should add its price to the score and return
  `data.pkBattle: { pkId, targetSide, scoreA, scoreB }`.

### 5.3 Winning

**Seen:** `winRate` is `null` on all five gifts. Please confirm that `null` does
not mean "never wins", and that a win returns `luckyRewardTriggered: true` with
`luckyRewardCoins`.

## 6. Please send back

1. `GET /api/v1/pk/gifts` and `GET /api/economy/gift-list`: one 300 coin gift
   from each, as JSON.
2. The reply of `POST /api/v1/pk/{pkId}/gifts` for that gift, and both scores
   before and after.
3. The reply of `POST /api/gifts/lucky/send` with `channel_id` from a live stream.
4. `GET /api/v1/pk/{pkId}` for a battle with one real viewer in each room.
