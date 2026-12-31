# Top-up coin packs: changes needed from the backend

30 December 2026

`GET /api/billing/razorpay/packages` returns three wrong packs. The next app
build hides them with a temporary rule: a pack with fewer coins than its price
in rupees is not shown. Once the points below are live, we will remove that rule
and show exactly what the API returns.

| Coins now | Price | Coins at the normal rate (80 per rupee) |
|---|---|---|
| 1 | INR 300 | 24,000 |
| 1 | INR 400 | 32,000 |
| 1 | INR 500 | 40,000 |

## Please change

1. **Fix the data.** Delete or deactivate these three packs, or correct their
   coins. The amounts in the last column are only a suggestion.
2. **Return only active, valid packs** from
   `GET /api/billing/razorpay/packages`. Please check
   `GET /api/economy/package-list` for the same packs too.
3. **Reject them in the create-order API.** An inactive or invalid `packageId`
   must return an error and must not create a Razorpay order. Older app versions
   still show these packs, so hiding them in the new app is not enough.
4. **Check packs when an admin saves them.** Coins and price must be above 0,
   and coins must not be lower than the price in rupees.
5. **Check past orders.** Tell us if anyone has already paid for one of these
   packs, so their coins can be corrected or the payment refunded.

## No change to the response format

Please keep the current fields:

```json
{
  "statusCode": 1,
  "data": [
    {
      "id": "<package id>",
      "name": "<package name>",
      "coins": 8000,
      "amount": 100,
      "amountInPaise": 10000,
      "currency": "INR"
    }
  ]
}
```

`coins` is what the user receives. `amount` is the price in rupees.

## Please send back

1. The full live response of `GET /api/billing/razorpay/packages?currency=INR`.
2. The reply of the create-order API for one of the three removed packs.
