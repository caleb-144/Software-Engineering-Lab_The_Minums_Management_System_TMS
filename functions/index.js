/**
 * THE MINUM'S online payments through ToyyibPay (FPX online banking + credit/debit card).
 *
 *  createPayment   (callable)  the app asks for a payment link for one of the customer's orders.
 *  toyyibCallback  (HTTPS)     ToyyibPay calls this when the customer has paid. It checks the
 *                              signature, then asks ToyyibPay again, and only then marks the order paid.
 *
 * The ToyyibPay secret key lives in Functions secrets (TOYYIBPAY_SECRET), never in the app.
 */
const crypto = require('crypto');
const { onCall, onRequest, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret, defineString } = require('firebase-functions/params');
const logger = require('firebase-functions/logger');
const admin = require('firebase-admin');

admin.initializeApp();
const db = admin.firestore();

const SECRET = defineSecret('TOYYIBPAY_SECRET');
const CATEGORY = defineString('TOYYIBPAY_CATEGORY');
const SANDBOX = defineString('TOYYIBPAY_SANDBOX', { default: 'true' });
const SITE_URL = defineString('SITE_URL', { default: 'https://the-minum-s.web.app' });

const REGION = 'asia-southeast1'; // Singapore, closest to Malaysia

const host = () => (SANDBOX.value() === 'false' ? 'https://toyyibpay.com' : 'https://dev.toyyibpay.com');

// order.payment values written by the app -> ToyyibPay channel (0 = FPX, 1 = card)
const CHANNEL = { 'FPX online banking': '0', 'Credit / debit card': '1' };

const orderTotal = (o) => {
  const sub = (o.lines || []).reduce((s, l) => s + Number(l.qty) * Number(l.unitPrice), 0);
  return Math.round((sub - Number(o.discount || 0)) * 100) / 100;
};

// ToyyibPay allows only letters, numbers, spaces and _ in names/descriptions
const clean = (s, max) => String(s).replace(/[^A-Za-z0-9 _]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, max);

async function post(path, fields) {
  const res = await fetch(`${host()}/index.php/api/${path}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams(fields).toString(),
  });
  const text = await res.text();
  try {
    return JSON.parse(text);
  } catch (_) {
    return text; // ToyyibPay sometimes answers with plain-text error codes like [KEY-DID-NOT-EXIST]
  }
}

exports.createPayment = onCall({ region: REGION, secrets: [SECRET] }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Please log in.');
  const orderId = String(req.data?.orderId || '');
  if (!orderId) throw new HttpsError('invalid-argument', 'Missing order.');

  const ref = db.collection('orders').doc(orderId);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError('not-found', 'Order not found.');
  const o = snap.data();
  if (o.customerId !== req.auth.uid) throw new HttpsError('permission-denied', 'This is not your order.');
  if (o.paid) throw new HttpsError('failed-precondition', 'This order is already paid.');
  if (o.status === 'cancelled') throw new HttpsError('failed-precondition', 'This order was cancelled.');
  const channel = CHANNEL[o.payment];
  if (channel === undefined) throw new HttpsError('failed-precondition', 'This order is not an online payment.');

  const total = orderTotal(o);
  if (!(total >= 1)) throw new HttpsError('failed-precondition', 'Online payment needs at least RM 1.00.');

  // reuse the bill if the customer taps "Pay now" again for the same order and amount
  if (o.billCode && o.billAmount === total) {
    return { url: `${host()}/${o.billCode}`, billCode: o.billCode };
  }

  const user = (await db.collection('users').doc(req.auth.uid).get()).data() || {};
  const fields = {
    userSecretKey: SECRET.value(),
    categoryCode: CATEGORY.value(),
    billName: clean(`THE MINUMS Order ${o.number}`, 30),
    billDescription: clean(`${o.branchName || 'THE MINUMS'} order ${o.number}`, 100),
    billPriceSetting: '1', // fixed amount
    billPayorInfo: '0',
    billAmount: String(Math.round(total * 100)), // ToyyibPay wants cents
    billReturnUrl: `${SITE_URL.value()}/pay-return.html`,
    billCallbackUrl: `https://${REGION}-${process.env.GCLOUD_PROJECT}.cloudfunctions.net/toyyibCallback`,
    billExternalReferenceNo: orderId,
    billTo: clean(o.customerName || user.name || 'Customer', 60),
    billEmail: user.email || req.auth.token.email || '',
    billPhone: (user.phone || '').replace(/[^0-9]/g, '') || '0123456789',
    billPaymentChannel: channel,
    billChargeToCustomer: '', // blank = THE MINUM'S pays the gateway fee; see the guide to change it
  };
  const out = await post('createBill', fields);
  const billCode = Array.isArray(out) && out[0] && out[0].BillCode;
  if (!billCode) {
    logger.error('createBill failed', out);
    throw new HttpsError('internal', 'The payment gateway did not accept the order. Please try again.');
  }
  await ref.update({ billCode, billAmount: total });
  return { url: `${host()}/${billCode}`, billCode };
});

exports.toyyibCallback = onRequest({ region: REGION, secrets: [SECRET] }, async (req, res) => {
  try {
    const b = req.body || {};
    const { refno = '', status = '', billcode = '', order_id = '', hash = '' } = b;

    // 1) signature: MD5(secret + status + order_id + refno + "ok")
    const want = crypto.createHash('md5').update(`${SECRET.value()}${status}${order_id}${refno}ok`).digest('hex');
    if (!hash || hash !== want) {
      logger.warn('Callback with a bad signature', { order_id });
      return res.status(400).send('bad signature');
    }
    if (String(status) !== '1') return res.status(200).send('noted'); // pending or failed: nothing to do

    // 2) ask ToyyibPay directly, so a forged request can never mark an order as paid
    const tx = await post('getBillTransactions', { billCode: billcode, userSecretKey: SECRET.value() });
    const paid = Array.isArray(tx) && tx.find((t) => String(t.billpaymentStatus) === '1' &&
      String(t.billExternalReferenceNo) === String(order_id));
    if (!paid) {
      logger.warn('Gateway does not confirm this payment', { order_id, billcode });
      return res.status(200).send('not confirmed');
    }

    // 3) mark the order paid
    const ref = db.collection('orders').doc(String(order_id));
    await db.runTransaction(async (t) => {
      const s = await t.get(ref);
      if (!s.exists) return;
      const o = s.data();
      if (o.paid || o.billCode !== billcode) return; // already done, or a different bill
      const got = Number(paid.billpaymentAmount); // RM, e.g. "11.50"
      const total = orderTotal(o);
      if (Math.abs(got - total) > 0.01 && Math.abs(got / 100 - total) > 0.01) {
        logger.error('Amount mismatch', { order_id, got, total });
        return;
      }
      t.update(ref, {
        paid: true,
        paidAt: new Date().toISOString(),
        paymentRef: String(refno),
        paymentChannel: String(paid.billpaymentChannel || ''),
      });
    });
    return res.status(200).send('ok');
  } catch (e) {
    logger.error('toyyibCallback failed', e);
    return res.status(500).send('error');
  }
});
