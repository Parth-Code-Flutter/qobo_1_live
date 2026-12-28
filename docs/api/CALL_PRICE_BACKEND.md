# New 1:1 call price: backend changes

The real charge is made on the server, so the new price only takes effect once
these changes are live.

## The rule

| Per minute of a connected call | Old | New |
|---|---|---|
| Caller pays | 120 | **1800** |
| Host gets | 60 | **1000** |
| Company gets | 60 | **800** |

The caller pays **30 coins per second**. The split is no longer 50/50: the host
gets 1000/1800 and the company the rest.

The same price is used for voice and video, and for every host. The host's own
`coinsPerSecond` in the profile must not change it.

## 1. Charging: `POST /api/call/direct/end` and `POST /api/economy/calling/charge`

```js
const CALLER_PER_SECOND = 30;
const HOST_PER_MINUTE = 1000;

const paidSeconds = Math.min(seconds, Math.floor(caller.coins / CALLER_PER_SECOND));
const totalCoinsDeducted = paidSeconds * CALLER_PER_SECOND;
const hostEarnedDiamonds = Math.floor((paidSeconds * HOST_PER_MINUTE) / 60);
const platformCommission = totalCoinsDeducted - hostEarnedDiamonds;
```

Round once, on the whole call. Rounding every second (16 or 17) gives a wrong
total for the minute.

| Seconds | Caller pays | Host gets | Company gets |
|---|---|---|---|
| 1 | 30 | 16 | 14 |
| 10 | 300 | 166 | 134 |
| 30 | 900 | 500 | 400 |
| 60 | 1800 | 1000 | 800 |
| 90 | 2700 | 1500 | 1200 |

- `seconds` counts from `connectedAt`, never from ringing. Check the app's
  `durationSeconds` against the server's own time.
- Both phones call `/direct/end`. Charge one `callId` only once, and give both the
  same billing in the reply.
- A balance must never go below zero.
- If a phone loses its connection and never calls `/direct/end`, the server must
  end and charge the call itself.

Reply (same names as today):

```json
{
  "statusCode": 1,
  "data": {
    "callId": "vc_123",
    "billing": {
      "durationSeconds": 60,
      "totalCoinsDeducted": 1800,
      "hostEarnedDiamonds": 1000,
      "platformCommission": 800
    }
  }
}
```

## 2. Starting: `POST /api/call/direct/start` (and `/api/call/start`)

- Send `"coinsPerSecond": 30`. The app shows this rate during the call.
- Raise the minimum balance from **50** to **1800** (one minute). 50 coins now buy
  one second. Reply with a clear message such as "You need 1800 coins to call".

## 3. Accepting: `POST /api/call/direct/respond`

Send the rates in `data`, so the host sees the right earnings:

```json
{ "coinsPerSecond": 30, "hostCoinsPerSecond": 16.6667 }
```

Without them the app uses 1800 and 1000 a minute.

## 4. Lists: Calls tab hosts, search and call history

- `voiceCoinsPerSecond` and `videoCoinsPerSecond` must both be **30**. Today they are
  `host.coinsPerSecond || 0.5` and double that, so the cards would show a price
  that is not the one charged.
- Old calls in the history keep the amounts they were charged.

## 5. Reports

Agency and admin reports that assume 50% must use the saved `hostEarnedDiamonds`
and `platformCommission` of each call.

## Please confirm

1. Is video the same price as voice? (Assumed yes.)
2. Is the agency owner's commission taken from the company's 800? (Assumed yes, the
   host always gets the full 1000.)
3. On which date does the new price go live? The new app version should be released
   at the same time.

## Test

- 60 seconds, caller has 5000: caller 3200, host +1000, company +800.
- 60 seconds, caller has 2000: caller 200.
- Caller has 1000 when the call runs out: 33 seconds charged, 990 coins, host +550.
- Both phones end the same call: charged once.
