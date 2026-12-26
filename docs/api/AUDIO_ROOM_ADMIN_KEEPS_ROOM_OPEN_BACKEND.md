# Audio room: the admin keeps the room open when the host leaves

For the backend team. The mobile app side is already built. It stays switched off until the server sends `adminCanRunRoom: true` (section 2).

## The problem

1. The host opens an audio room and makes someone an admin with `POST /api/room/admin-action` (`make_admin`).
2. The host leaves.
3. Today the room closes for everyone.

## What we need

| Situation | Result |
|---|---|
| Host leaves, at least one admin is in the room | Room **stays open**. The admin runs it. |
| Host leaves, no admin in the room | Leaving is refused (section 3). The host can still end the room. |
| Host chooses "End Room" | Room closes for everyone, as today. |
| Host is away, admin chooses "End Room" | Room closes for everyone. |
| Host is away, one of several admins leaves | Room stays open. |
| Host is away, the **last** admin leaves | Server closes the room. |
| Host comes back | They are the host again. The admin stays an admin. |

This applies to **AUDIO** rooms only. VIDEO rooms and live streams do not change.

All successful replies must contain `"statusCode": 1`, as they do now. The app treats anything else as a failure.

---

## 1. Data to keep per room

- `hostId`: never changes, also while the host is away.
- `hostPresent`: is the host in the room now?
- Admins: a user stays an admin until the host uses `remove_admin`, they are kicked, or they leave the room. Moving from a seat to the floor must **not** remove the admin role.

## 2. `GET /api/room/seats`: new fields

The app calls this every 2 seconds. Add these fields directly inside `data`. Keep every existing field.

```json
{
  "statusCode": 1,
  "message": "Seats fetched",
  "data": {
    "adminCanRunRoom": true,
    "hostPresent": false,
    "adminIds": ["user-id-of-admin"],
    "currentUserIsHost": false,
    "roomStatus": "active",
    "host_id": "host-user-id",
    "seats": [
      { "seatNo": 2, "userId": "user-id-of-admin", "name": "Asha", "role": "speaker", "isAdmin": true }
    ],
    "floor_audience": []
  }
}
```

| Field | Type | Meaning |
|---|---|---|
| `adminCanRunRoom` | boolean | **Switches the feature on in the app.** Send `true` for AUDIO rooms only after sections 3 to 7 are live. |
| `hostPresent` | boolean | `false` while the host is away. |
| `adminIds` | string[] | User ids of all admins who are **in the room now**, on a seat or on the floor. Do not include the host. Send `[]` when there are none. |
| `currentUserIsHost` | boolean | `true` when the caller (from the token) owns this room. |
| `roomStatus` | string | `active` or `ended`. |

Use real JSON booleans, not `"true"` or `1`.

Also:

- While the host is away, nobody else may take seat 1. It is kept for the host.
- Seat action replies that already return `seats` (for example `POST /api/room/mic-action`) should include the same new fields.

## 3. `POST /api/room/leave`: the host leaves

When the host leaves the room to an admin, the app sends one new field:

```json
{ "room_id": "room-id", "keep_room_open": true }
```

**If an admin is in the room:**

1. Set `hostPresent = false`. Free the host's place, but keep `hostId`.
2. Do **not** end the room, close the Zego room, or send `room_closed`.
3. Reply:

```json
{
  "statusCode": 1,
  "message": "Left room",
  "data": { "room_id": "room-id", "roomStatus": "active", "hostPresent": false }
}
```

**If no admin is in the room** (for example the admin left a second earlier), change nothing and reply:

```json
{
  "statusCode": 0,
  "message": "No admin is in the room. End the room instead.",
  "error": "NO_ADMIN_IN_ROOM"
}
```

The app shows `message` and the host stays in the room. Check for an admin and update the room in **one transaction**, so that the host and the last admin cannot both leave an open room behind.

## 4. `POST /api/room/leave`: an admin or guest leaves

The request does not change: `{ "room_id": "room-id" }`.

- Host present: same as today.
- Host away and another admin is still in the room: the room stays open.
- Host away and this was the **last** admin: end the room (section 6).

## 5. `POST /api/room/end`: who may end the room

The request does not change: `{ "room_id": "room-id" }`.

| Caller | Allowed |
|---|---|
| Host | Always |
| Room admin | Only while `hostPresent` is `false` |
| Anyone else | No: `403`, `"error": "FORBIDDEN"` |

If the room has already ended, reply with success. Do not return an error.

## 6. When a room ends

This is the same for every way a room can end:

1. Set the status to `ended` and remove the room from `GET /api/room/list`.
2. Send this event to everyone in the room's socket channel, except the person who ended it:

```json
{
  "event": "room_closed",
  "roomId": "room-id",
  "reason": "The room was ended by the admin."
}
```

Always send `reason`, because the app shows it to the users. Suggested texts:

- Ended by the host: `The host ended this room.`
- Ended by an admin: `The room was ended by the admin.`
- Last admin left: `The admin left, so this room has ended.`

3. After that, `GET /api/room/seats` for this room must reply with `statusCode: 1` and `"roomStatus": "ended"` for at least 5 minutes. This moves users out if they missed the event.

## 7. What the admin may do while the host is away

The app already shows admins these tools. The server must accept them from an admin of that room:

- `GET /api/room/seat-requests` and `POST /api/room/seat-request/respond` (**important:** the app now calls these from the admin's phone while the host is away. Without them, guests cannot get a seat.)
- `POST /api/room/mic-action` (mute, unmute, lock, unlock, move to floor, place on a seat)
- `POST /api/room/invite`, `GET /api/room/invite-candidates`
- `POST /api/room/kick`
- `POST /api/room/change-background`

Send the `seat_request` socket event to the admins as well while the host is away.

Only the host can use `make_admin` and `remove_admin`. An admin cannot kick the host.

## 8. The host comes back

- An away host's room must stay in `GET /api/room/list`.
- `POST /api/room/join` by the owner must work without approval. Set `hostPresent = true` and put them back on seat 1.
- `GET /api/room/seats` then returns `currentUserIsHost: true` to them. The app uses this to give back the host controls.
- Do not start a new earnings session. The earnings of this room continue.

## 9. App closed, phone off or no internet

`/leave` is never called in these cases, so the server has to notice, for example when the socket disconnects. Wait **60 seconds**, so that a short network problem changes nothing.

| Who is gone for more than 60 seconds | Result |
|---|---|
| Host, and an admin is in the room | Same as section 3: the room stays open |
| Host, and no admin is in the room | Same as today |
| Last admin, while the host is away | End the room (section 6) |

---

## Please confirm

1. **Host opens a new room while the old one is still run by an admin.** Our suggestion: end the old room first (section 6), so a host never has two open rooms.
2. **Gifts to "everyone in the room" while the host is away.** The app no longer adds the host as a receiver. Please confirm the server does not add them either.
3. Is 60 seconds right for section 9?

## Test checklist

Use three accounts: Host (H), Admin (A) and Guest (G).

- [ ] H makes A admin and leaves. The room stays open for A and G. `/seats` shows `hostPresent: false`.
- [ ] Same test with **only** H and A in the room. A stays in the room.
- [ ] G requests a seat while H is away. A gets the request and can accept it.
- [ ] A ends the room while H is away. G gets `room_closed` with a reason, and the room leaves the list.
- [ ] A leaves as the last admin while H is away. The room closes.
- [ ] Two admins, H away: one leaves and the room stays open. The second leaves and it closes.
- [ ] H comes back from the room list. `/seats` shows `currentUserIsHost: true` and `hostPresent: true`.
- [ ] A calls `/end` while H is present: `403`.
- [ ] G calls `/end`: always `403`.
- [ ] H calls `/leave` with `keep_room_open: true` and no admin in the room: `NO_ADMIN_IN_ROOM`, and the room stays open with H.
- [ ] A moves from a seat to the floor. A is still in `adminIds`.
- [ ] H's app is force-closed with A in the room. After 60 seconds the room is still open and `hostPresent` is `false`.
- [ ] VIDEO rooms and live streams behave as before.

**Please send back:** the test server URL, and one real `/seats` reply taken while the host is away.
