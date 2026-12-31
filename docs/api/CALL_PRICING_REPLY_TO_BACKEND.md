# 1:1 call pricing: reply to the backend team

29 December 2026. This describes the next app build. It was checked in code and
with automated tests, using sample replies. It was not checked with a real call.

## 1. Wallet (`GET /api/economy/wallet`)

- **Caller: yes.** "My Diamonds" reads `diamonds`, then `purchasedCoins`. It
  drops by 1800 when your reply does.
- **Host: yes.** "My Coins" reads `coins`, then `myCoins` / `earnings`. It rises
  by 1000 when your reply does.
- The app shows your numbers. It does not calculate the balance itself.

## 2. Transaction history (`GET /api/economy/history`)

- **Yes, from the next build.** The rows show under Calls > Call history >
  Coins. Earlier builds had no button that opened them. For calls the app takes the amount and the sign
  from `formattedAmount`. Caller: "Call Charge", −1,800. Host: "Call Earned",
  +1,000.
- The amount in brackets is removed from the title, so it is not shown twice.
- Please always send the `+` or `-` sign in `formattedAmount` for calls.
- Please tell us when the +1000 fix for the host is deployed.

## 3. Call history and end of call

- **Call history row:** it shows no coins for either side, only the type,
  duration and time. So the host never sees 1800 there. If you want an amount
  there, please add `hostEarnedDiamonds` to `GET /api/call/history`.
- **Final summary: yes, from the next build.** After `/direct/end` the app shows
  `data.billing`: "Call ended • 1 min • 1,800 coins spent" for the caller and
  "Call ended • 1 min • 1,000 coins earned" for the host.
- **Wallet refresh: yes.** The app asks for the wallet again after the call
  ends, and each time the wallet screen opens.

## Please confirm

1. Is a call always taken from `diamonds` / `purchasedCoins`, and never from the
   earned `coins`?
2. If a caller has 0 diamonds and 5,000 earned coins, does `/direct/start`
   refuse the call? The app lets you decide today. If the answer is yes, we will
   stop the call in the app before it reaches you.
3. Please send one real caller row and one real host row from
   `GET /api/economy/history` after the deploy.
