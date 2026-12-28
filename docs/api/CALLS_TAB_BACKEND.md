# Calls tab: what the app needs from the backend

The Calls tab lists hosts who are live now, with **Audio Call** and **Video Call**
buttons. The app side is built and uses only existing endpoints.

| Used for | Endpoint |
|---|---|
| Live streams | `GET /api/live-streaming/list?page=1&limit=50` |
| Audio and video rooms | `GET /api/room/list?type=audio` and `type=video`, `page=1&limit=50` |
| Who is in a PK battle | `GET /api/pk/active?room_id=…`, once per live room |
| Open a card | `POST /api/live-streaming/join` or `POST /api/room/join` |
| Start a call | `POST /api/call/start` with `calleeUserId`, `callType: voice` or `video` |
| History, search | `GET /api/call/history`, `GET /api/call/users/search` |

## 1. Calling a host who is live (must be answered)

Every host in this list is live. If a host accepts a call, their phone has to
leave the live to join it, because both use the same video engine. The live
then stops for the audience.

Please tell us:

1. What does `POST /api/call/start` do today when the callee is hosting an audio
   room, a video room, a live stream or a PK battle? Does it ring or refuse?
2. If it refuses, please return status `409` with a message we can show, for
   example `"Neha is live right now. Try again later."`, and charge nothing.
3. If it rings and the host accepts, what happens on the server to the room, its
   audience and a running PK battle?

The product owner will decide whether live hosts may be called. The server must
enforce that rule, since older app versions can also start calls.

## 2. PK battle marker in both lists (needed for speed)

Add this to every item of `/api/room/list` and `/api/live-streaming/list`:

```json
{ "isPkActive": true }
```

`true` while a battle runs in that room (countdown included), otherwise `false`.
Always send it, also when `false`. The app already reads it and then stops
calling `/api/pk/active` once per room.

## 3. Fields every list item must have (please confirm)

| Field | Without it |
|---|---|
| `id` | the card is not shown |
| `hostId`, or `host.id` | the call buttons are greyed out |
| `hostName`, or `host.name` | the room name is shown instead |
| `hostAvatar`, or `host.displayPicture` | the cover image or an initial is shown |
| `viewerCount` | no viewer count is shown |
| `liveStreamingId` or `zegoLiveId` (live streams) | the stream may not open |

- `viewerCount` must be people, not the heat score.
- Ended rooms must leave the lists at once. Otherwise the tap only shows an error.

## 4. Call settings in both lists (optional)

```json
{
  "acceptsVoiceCall": true,
  "acceptsVideoCall": true,
  "voiceCoinsPerSecond": 0.5,
  "videoCoinsPerSecond": 1.0
}
```

The search endpoint already sends these. The app does not read them from the
lists yet. With them it could grey out a call type the host has turned off, and
show the price before the call.
