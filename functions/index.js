const { onRequest } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const express = require("express");
const cors = require("cors");
const { randomUUID } = require("crypto");

admin.initializeApp();

const db = admin.firestore();
const app = express();

app.use(cors({ origin: true }));
app.use(express.json());

app.get("/", (req, res) => {
  return res.json({
    ok: true,
    service: "Ihtiyacim Market",
    version: "2.0.0",
    mode: "test",
  });
});

// TEST ÖDEME OLUŞTURMA

app.post("/create-payment", async (req, res) => {
  try {

    // Gerçek banka ve Firestore işlemlerini engelle
    if (
      process.env.FUNCTIONS_EMULATOR !== "true" ||
      !process.env.FIRESTORE_EMULATOR_HOST
    ) {
      return res.status(503).json({
        ok: false,
        message: "Test emülatörleri aktif değil.",
      });
    }

    const { bank } = req.body || {};

    if (typeof bank !== "string" || !bank.trim()) {
      return res.status(400).json({
        ok: false,
        message: "Banka seçilmedi.",
      });
    }

    const paymentId = "IHT-" + randomUUID();

    const payment = {
      paymentId: paymentId,
      bank: bank.trim(),
      amount: 1.00,
      amountKurus: 100,
      currency: "TRY",
      paymentMethod: "bank_account",
      status: "pending",
      testMode: true,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    await db
      .collection("payment_tests")
      .doc(paymentId)
      .set(payment);

    return res.json({
      ok: true,
      testMode: true,
      paymentId: paymentId,
      bank: bank.trim(),
      amount: 1.00,
      currency: "TRY",
      status: "pending",
      message: "Test ödeme kaydı oluşturuldu.",
    });

  } catch (error) {
    console.error("Ödeme hatası:", error);

    return res.status(500).json({
      ok: false,
      message: "Test ödeme kaydı oluşturulamadı.",
    });
  }
});

exports.marketPayment = onRequest(
  { region: "europe-west1" },
  app
);