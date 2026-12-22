# Online payments with ToyyibPay (FPX + credit/debit card)

## Option A: free test mode (no Blaze, no ToyyibPay account)

The app can show a **pretend FPX / card payment page** and then mark the order paid. Nothing is charged and no
server is needed, so the free Spark plan is enough. Use this while the app is not public.

1. Publish the new `firestore.rules` (Firebase console > Firestore > Rules > Publish).
2. In Firestore create the document: collection `meta`, document id `settings`, field `demoPayments` (boolean) = `true`.
3. `kDemoPayments = true` in `lib/seed.dart` (it is by default). Run the app, choose FPX or card, place the order:
   you get the demo payment page with **Pay (simulate success)** and **Simulate failed payment** buttons.

**Before going live:** set `kDemoPayments = false`, and set `meta/settings.demoPayments` to `false` (or delete it).
Otherwise a customer could mark their own order as paid without paying. Then follow Option B.

## Option B: real payments with ToyyibPay (needs Blaze plan)

The app is already wired up. What you do now is create the ToyyibPay account, switch on Firebase's
pay-as-you-go plan, and deploy the two small server functions in the `functions/` folder.
**Do it in sandbox (fake money) first, then go live.**

## How it works (so the steps make sense)

1. Customer picks **FPX online banking** or **Credit / debit card** and taps *Place order*.
2. The app saves the order (unpaid) and asks the function `createPayment` for a payment link.
3. The function creates a ToyyibPay bill for that order and the app opens the ToyyibPay page.
4. The customer pays with their bank / card on ToyyibPay's page. **Your app never sees card or bank details.**
5. ToyyibPay calls the function `toyyibCallback`. It checks ToyyibPay's signature, asks ToyyibPay again to
   confirm, and only then marks the order **paid**. Staff and manager screens update by themselves.
6. If the customer closes the page, the order stays "Unpaid" and the order screen shows a **Pay now** button.

Your ToyyibPay secret key stays on the server (Firebase secret). It is never in the app.

---

## Step 1. ToyyibPay sandbox account

1. Go to **https://dev.toyyibpay.com** (the sandbox) and register. It is separate from the live site.
2. Log in. In your account/profile page, copy your **User Secret Key**.
3. In the dashboard open **Category** and create one (for example `THE MINUMS Orders`). Copy its **Category Code**.

Keep both values; you need them in Step 4 and 5.

## Step 2. Firebase Blaze plan (needed for Cloud Functions)

1. Firebase console > project `the-minum-s` > bottom-left **Upgrade** > choose **Blaze** and add a billing card.
2. Google Cloud console > **Billing > Budgets & alerts** > create a small budget (for example RM 20) with e-mail alerts.
   Blaze has a free monthly allowance; a small cafe normally stays inside it, but set the alert anyway.

## Step 3. Install the tools (once)

Install Node.js 20 or newer from nodejs.org, then in a terminal:

```
npm install -g firebase-tools
firebase login
cd <your project folder>      # the folder that contains firebase.json
firebase use the-minum-s
```

## Step 4. Fill in the settings

1. Copy `functions/.env.example` to `functions/.env`.
2. Edit `functions/.env`:
   ```
   TOYYIBPAY_CATEGORY=<your sandbox category code>
   TOYYIBPAY_SANDBOX=true
   SITE_URL=https://the-minum-s.web.app
   ```
3. Store the secret key (it asks you to paste it; it is not saved in any file):
   ```
   firebase functions:secrets:set TOYYIBPAY_SECRET
   ```

## Step 5. Deploy

```
cd functions
npm install
cd ..
firebase deploy --only functions,hosting,firestore:rules
```

The first deploy may ask to enable a few Google services; answer **Y**. When it finishes it prints the
function addresses (`createPayment`, `toyyibCallback`). Nothing to copy: the app finds them by itself.

## Step 6. Update the app and test in sandbox

1. Run `flutter pub get` (new packages: `cloud_functions`, `url_launcher`) and run the app.
2. Log in as a customer, add a drink, choose **FPX online banking**, tap **Place order**.
3. The ToyyibPay sandbox page opens. Choose the test bank/option it offers and complete the fake payment.
4. Go back to the app. The order should change to **Paid** within a few seconds.
5. If it does not, open Firebase console > **Functions > Logs** and look at `toyyibCallback` (see Troubleshooting).

Test a card order and a cancelled / abandoned payment as well. Minimum online amount is **RM 1.00**.

## Step 7. Go live

1. Register at **https://toyyibpay.com** (the real site) and finish their business / bank verification.
   They approve you before real money can be collected. Follow what their dashboard asks for.
2. In the live account copy the new **User Secret Key** and create a **Category** (new code).
3. Edit `functions/.env`: new `TOYYIBPAY_CATEGORY`, and `TOYYIBPAY_SANDBOX=false`.
4. `firebase functions:secrets:set TOYYIBPAY_SECRET` and paste the **live** key.
5. `firebase deploy --only functions`
6. Make one real RM 1.00 order to check, then refund it from your ToyyibPay dashboard if you like.

## Who pays the gateway fee?

By default THE MINUM'S pays ToyyibPay's charges (the customer pays only the order total).
To pass the FPX fee on to the customer, set `billChargeToCustomer` in `functions/index.js`
(see ToyyibPay's API reference: `0` = FPX fee to customer, `1` = card fee to customer, `2` = both).
Check ToyyibPay's current fees on their website; they change.

## Troubleshooting

| Problem | Likely cause |
|---|---|
| "Online payment is not switched on yet" | Functions are not deployed (Step 5), or the project is not on Blaze. |
| "The payment gateway did not accept the order" | Functions log shows `[KEY-DID-NOT-EXIST]`: sandbox key used with live setting or the other way round. Match `TOYYIBPAY_SANDBOX` to the account the key came from. `[CATEGORY-NOT-MATCH]`: category code is from the other environment. |
| Paid on ToyyibPay but the order is still Unpaid | Look at the `toyyibCallback` log. "bad signature" = wrong secret key stored; "not confirmed" = ToyyibPay did not report the bill as paid yet; "Amount mismatch" = amount differs from the order total. Staff can still tap **Mark paid** by hand. |
| `createPayment` says permission or not-found | Wrong region or project. The functions run in `asia-southeast1`. |

## Things to know

* **One ToyyibPay account = one settlement account.** All branches' online payments go to the same bank account.
  ToyyibPay has a split-payment feature if each branch needs its own; ask me and I can add it.
* An online order that is placed but never paid keeps its stock reserved until the customer cancels it
  (Cancel is allowed while unpaid) or staff cancel it. Auto-cancel after some minutes can be added.
* A paid online order cannot be cancelled in the app: refunds are done by you in the ToyyibPay dashboard.
* The app code only talks to your own function. Card numbers and bank logins never touch Firebase or the app.

Reference: ToyyibPay API reference, https://toyyibpay.com/apireference/
