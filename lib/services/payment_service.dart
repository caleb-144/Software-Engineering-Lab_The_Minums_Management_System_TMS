import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../screens/customer/demo_pay_screen.dart';
import '../seed.dart';

/// Online payment (FPX / card) through ToyyibPay. The secret key stays on the server:
/// the app only asks the `createPayment` Cloud Function for a payment link and opens it.
class PaymentService {
  static FirebaseFunctions get _fn => FirebaseFunctions.instanceFor(region: 'asia-southeast1');

  /// Starts payment for [orderId]: the pretend page in test mode, ToyyibPay otherwise.
  static Future<String?> start(BuildContext context, String orderId) async {
    if (kDemoPayments) {
      await Navigator.push<bool>(
          context, MaterialPageRoute(builder: (_) => DemoPayScreen(orderId: orderId)));
      return null;
    }
    return pay(orderId);
  }

  /// Opens the ToyyibPay page for [orderId]. Returns an error message, or null when it opened.
  static Future<String?> pay(String orderId) async {
    try {
      final res = await _fn
          .httpsCallable('createPayment')
          .call<Map<Object?, Object?>>({'orderId': orderId})
          .timeout(const Duration(seconds: 25));
      final url = res.data['url'] as String?;
      if (url == null || url.isEmpty) return 'No payment link received. Please try again.';
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      return ok ? null : 'Could not open the payment page.';
    } on FirebaseFunctionsException catch (e) {
      debugPrint('createPayment: ${e.code} ${e.message}');
      if (e.code == 'not-found' || e.code == 'unimplemented') {
        return 'Online payment is not switched on yet (the payment functions are not deployed).';
      }
      return e.message ?? 'Could not start the payment.';
    } catch (e) {
      debugPrint('createPayment: $e');
      return 'Could not reach the payment service. Check your connection and try again.';
    }
  }
}
