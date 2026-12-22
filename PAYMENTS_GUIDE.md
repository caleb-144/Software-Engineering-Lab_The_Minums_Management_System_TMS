# FPX and credit/debit card payments for THE MINUM'S

**Short answer:** it is possible, but it cannot be done inside the app alone. FPX (online banking)
and cards must go through a licensed payment gateway, and the gateway has to tell your server
"this order is paid". The app never sees card numbers or bank logins.

Today the app takes **Cash at counter** and **QR at counter**. The FPX and Card buttons in the cart
are placeholders that explain this.

## How it works

1. Customer taps **Place order** and chooses FPX or Card.
2. The app creates the order (status `pending`, `paid: false`) as it does now.
3. A small server function asks the gateway for a **hosted payment page** for that order and returns its link.
4. The app opens the link (browser / in-app web view). The customer pays with their bank (FPX) or card on the gateway's page.
5. The gateway calls your server (a **webhook**) when payment succeeds.
6. The webhook sets `paid: true`, `paidAt` and `payment: "FPX"` on the order. Staff and manager screens update by themselves.

Step 3 and 5 need a server. On Firebase that is **Cloud Functions, which require the Blaze
(pay-as-you-go) plan**. Blaze has a free monthly allowance, but it needs a billing card on the account.
The free Spark plan cannot run them.

## Choosing a gateway (Malaysia)

Check each gateway's current fees, onboarding and settlement terms on its own website before choosing.
Options commonly used in Malaysia that support FPX:

| Gateway | FPX | Cards | Notes |
|---|---|---|---|
| Stripe | yes (MYR) | yes | Good documentation; has an official Firebase extension "Run Payments with Stripe". Business verification needed. |
| Billplz | yes | limited | Simple FPX payment pages; popular with small shops. |
| ToyyibPay | yes | no | Very simple, for small businesses. |
| Curlec (Razorpay) | yes | yes | Full gateway for Malaysian businesses. |

All of them need a registered business (SSM) or sole-proprietor registration and bank details, and give a
**sandbox / test mode** so you can try everything with fake money first.

## What to do

1. Pick a gateway and open a sandbox account.
2. Move the Firebase project to Blaze and set a **budget alert** so costs cannot surprise you.
3. Deploy two Cloud Functions: `createPayment` (callable, makes the payment link for an order) and
   `paymentWebhook` (HTTP, verifies the gateway's signature, then marks the order paid).
   Keep the gateway **secret key in Functions secrets**, never in the app.
4. In the app: show the FPX / Card buttons as real choices, call `createPayment`, open the returned link,
   and show "Waiting for payment…" until the order turns `paid`.
5. Tighten `firestore.rules` so **only the webhook** can set `paid: true` for online payments
   (cash/QR keeps working for staff).
6. Test in sandbox, then switch to live keys.

I can build steps 3 to 5 for you once you tell me which gateway you chose.

## Per-branch settlement

Each branch can have its own gateway account (money goes to that branch) or all branches can share the
company's account. Store the choice on the branch document if you need it.
