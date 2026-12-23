import 'dart:convert';
import 'package:http/http.dart' as http;

class PaymentService {
  static const String baseUrl =
      'http://127.0.0.1:3000';

  static Future<Map<String, dynamic>> createTestPayment({
    required String bank,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/create-payment'),
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'bank': bank,
      }),
    ).timeout(const Duration(seconds: 30));

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Geçersiz sunucu yanıtı');
    }

    if (response.statusCode != 200 ||
        decoded['ok'] != true ||
        decoded['testMode'] != true ||
        decoded['bank'] != bank ||
        decoded['paymentId'] is! String ||
        decoded['amount'] != 1 ||
        decoded['currency'] != 'TRY' ||
        decoded['status'] != 'pending') {
      throw Exception(
        'Test isteği reddedildi. HTTP: ${response.statusCode}',
      );
    }

    return decoded;
  }
}