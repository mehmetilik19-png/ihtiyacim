import 'package:flutter/material.dart';
import '../services/payment_service.dart';

class MarketCartPage extends StatefulWidget {
  const MarketCartPage({super.key});

  @override
  State<MarketCartPage> createState() =>
      _MarketCartPageState();
}

class _MarketCartPageState extends State<MarketCartPage> {
  final List<_CartItem> _items = [
    _CartItem(
      name: "Test Ürünü",
      price: 1.0,
      qty: 1,
    ),
  ];

  double get total => _items.fold(
    0.0,
        (sum, item) => sum + item.price * item.qty,
  );

  void _goToPayment() {
    if (_items.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BankPaymentPage(total: total),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        title: const Text("Sepetim"),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _items.isEmpty
                ? null
                : () {
              setState(() => _items.clear());
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _items.isEmpty
                ? const Center(
              child: Text("Sepetiniz boş"),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.shopping_bag_outlined,
                              size: 48,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.name,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _items.removeAt(index);
                                });
                              },
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            IconButton(
                              onPressed: () {
                                if (item.qty > 1) {
                                  setState(() => item.qty--);
                                }
                              },
                              icon: const Icon(
                                Icons.remove_circle_outline,
                              ),
                            ),
                            Text("${item.qty}"),
                            IconButton(
                              onPressed: () {
                                setState(() => item.qty++);
                              },
                              icon: const Icon(
                                Icons.add_circle_outline,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              "${(item.price * item.qty).toStringAsFixed(2)} TL",
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text(
                        "Toplam",
                        style: TextStyle(fontSize: 17),
                      ),
                      const Spacer(),
                      Text(
                        "${total.toStringAsFixed(2)} TL",
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade800,
                        foregroundColor: Colors.white,
                      ),
                      onPressed:
                      _items.isEmpty ? null : _goToPayment,
                      child: const Text("Ödemeye Geç"),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// SEPET MODELİ

class _CartItem {
  final String name;
  final double price;
  int qty;

  _CartItem({
    required this.name,
    required this.price,
    required this.qty,
  });
}

// BANKA ÖDEME EKRANI

class BankPaymentPage extends StatefulWidget {
  final double total;

  const BankPaymentPage({
    super.key,
    required this.total,
  });

  @override
  State<BankPaymentPage> createState() =>
      _BankPaymentPageState();
}

class _BankPaymentPageState
    extends State<BankPaymentPage> {
  String? selectedBank;

  bool isLoading = false;

  final List<String> banks = [
    "İş Bankası",
    "Ziraat Bankası",
    "Garanti BBVA",
    "Akbank",
    "Yapı Kredi",
    "VakıfBank",
    "Halkbank",
    "QNB",
    "DenizBank",
    "Diğer Bankalar",
  ];

  // YENİ ÖDEME TEST SİSTEMİ

  Future<void> _startPayment() async {
    if (selectedBank == null || isLoading) return;

    if ((widget.total * 100).round() != 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Test aşamasında sepet toplamı 1 TL olmalıdır.",
          ),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final data = await PaymentService.createTestPayment(
        bank: selectedBank!,
      );

      if (!mounted) return;

      if (data["ok"] == true &&
          data["testMode"] == true) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            icon: const Icon(
              Icons.check_circle_outline,
              color: Colors.green,
              size: 65,
            ),
            title: const Text(
              "Test Bağlantısı Başarılı",
              textAlign: TextAlign.center,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("Banka: ${data['bank']}"),
                const SizedBox(height: 10),
                Text("Tutar: ${data['amount']} TL"),
                const SizedBox(height: 10),
                const Text(
                  "İşlem Numarası",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                SelectableText(
                  "${data['paymentId']}",
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 15),
                const Text(
                  "Durum: Test isteği oluşturuldu",
                  style: TextStyle(
                    color: Colors.orange,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 15),
                const Text(
                  "Test işlemi. Gerçek para çekilmedi.",
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text("Tamam"),
              ),
            ],
          ),
        );
      } else {
        throw Exception(
          "Test işlemi kabul edilmedi.",
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text("Bağlantı hatası: $e"),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        title: const Text("Ödeme"),
        centerTitle: true,
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Icon(Icons.lock_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(
            child: Text(
              "İHTİYACIM",
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
          ),

          const SizedBox(height: 20),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Text("Test İşlem Tutarı"),
                  const SizedBox(height: 8),
                  Text(
                    "${widget.total.toStringAsFixed(2)} TL",
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          const Text(
            "Ödeme Yöntemi",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          const Card(
            child: ListTile(
              leading: Icon(
                Icons.account_balance,
                color: Colors.green,
              ),
              title: Text("Banka hesabıyla ödeme"),
              subtitle: Text(
                "Test amaçlı banka seçimi",
              ),
              trailing: Icon(
                Icons.check_circle,
                color: Colors.green,
              ),
            ),
          ),

          const SizedBox(height: 20),

          const Text(
            "Bankanızı Seçin",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          ...banks.map(
                (bank) => Card(
              color: selectedBank == bank
                  ? Colors.green.shade50
                  : Colors.white,
              child: ListTile(
                leading: const Icon(
                  Icons.account_balance_outlined,
                ),
                title: Text(bank),
                trailing: Icon(
                  selectedBank == bank
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: selectedBank == bank
                      ? Colors.green
                      : Colors.grey,
                ),
                onTap: isLoading
                    ? null
                    : () {
                  setState(() {
                    selectedBank = bank;
                  });
                },
              ),
            ),
          ),

          const SizedBox(height: 16),

          const Card(
            child: ListTile(
              enabled: false,
              leading: Icon(Icons.credit_card),
              title: Text("Kredi kartıyla ödeme"),
              subtitle: Text("Henüz aktif değil"),
            ),
          ),

          const SizedBox(height: 15),

          const Center(
            child: Text(
              "TEST MODU",
              style: TextStyle(
                color: Colors.orange,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          const Center(
            child: Text(
              "Gerçek ödeme alınmaz.",
              style: TextStyle(color: Colors.grey),
            ),
          ),
        ],
      ),

      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade800,
                foregroundColor: Colors.white,
              ),
              onPressed: selectedBank == null || isLoading
                  ? null
                  : _startPayment,
              icon: isLoading
                  ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : const Icon(Icons.lock_outline),
              label: Text(
                isLoading
                    ? "Bağlanıyor..."
                    : "${widget.total.toStringAsFixed(2)} TL Test Et",
              ),
            ),
          ),
        ),
      ),
    );
  }
}