const express = require("express");
const cors = require("cors");
const { randomUUID } = require("crypto");

const app = express();

app.use(cors());
app.use(express.json());

const banks = [
  "İş Bankası",
  "Ziraat Bankası",
  "Garanti BBVA",
  "Akbank",
  "Yapı Kredi",
  "VakıfBank",
  "Halkbank",
  "QNB",
  "DenizBank",
  "Diğer Bankalar"
];

app.get("/", (req, res) => {
  res.json({
    ok: true,
    testMode: true,
    message: "Ihtiyacim odeme test sunucusu aktif"
  });
});

app.post("/create-payment", (req, res) => {
  const bank = req.body?.bank;

  if (!banks.includes(bank)) {
    return res.status(400).json({
      ok: false,
      testMode: true,
      message: "Gecersiz banka secimi"
    });
  }

  const paymentId = "TEST-" + randomUUID();

  return res.status(200).json({
    ok: true,
    testMode: true,
    bank: bank,
    amount: 1.00,
    currency: "TRY",
    paymentId: paymentId,
    status: "pending"
  });
});

app.listen(3000, "127.0.0.1", () => {
  console.log("Ihtiyacim test sunucusu aktif: 3000");
});