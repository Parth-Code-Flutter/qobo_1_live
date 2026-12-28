# 1-on-1 Call Charging

## Rule

| Party | Per minute |
|-------|------------|
| **Caller A** | Debited **1800 coins** (30 per second) |
| **Callee B** | Credited **1000** |
| **Company** | Keeps **800** |

What the server must do for this is in [CALL_PRICE_BACKEND.md](CALL_PRICE_BACKEND.md).
The app's numbers are in `lib/utils/call_pricing.dart`.

## Endpoints

### Primary — auto charge on hangup

```http
POST /api/call/direct/end
Authorization: Bearer <JWT>
```

```json
{
  "callId": "vc_chat_...",
  "reason": "user_hangup",
  "durationSeconds": 10,
  "hostId": "9587736762"
}
```

When `durationSeconds > 0`, the backend runs `CallingService.chargeCall` automatically. **Do not** also call `/api/economy/calling/charge` for the same session.

### Manual / legacy — explicit charge

```http
POST /api/economy/calling/charge
Authorization: Bearer <JWT>
```

```json
{
  "hostId": "9587736762",
  "durationSeconds": 10
}
```

Use only when there is **no** server `callId` (legacy Firestore-only ring).

## Mobile integration (this app)

| Step | Behaviour |
|------|-----------|
| Call start | `POST /api/call/direct/start` → store `callId` / `zegoCallId` on call screen |
| During call | UI shows caller **1800/min** spend, callee **1000/min** earn (local preview); the call ends when the caller's coins run out |
| Hangup | `ChatVoiceCallController.finishCall()` → `POST /api/call/direct/end` with duration + callee `hostId` |
| Billing parse | `CallingChargeParser` reads `totalCoinsDeducted`, `hostEarnedDiamonds`, `platformCommission` from end/charge response |
| Wallet refresh | Both sides reload wallet after settle |

## Verification example

| | Before | After a 60 second call |
|--|--------|------------------------|
| Caller A coins | 5000 | 3200 (−1800) |
| Callee B diamonds | 9000 | 10000 (+1000) |
| Company | — | 800 |

## Files

- `lib/repo/calling/calling_repo.dart` — explicit charge
- `lib/repo/call/call_repo.dart` — direct/end with duration
- `lib/repo/calling/calling_charge_utils.dart` — response parser
- `lib/app/user_flow/messages/chat_voice_call/controllers/chat_voice_call_controller.dart` — settle on hangup
