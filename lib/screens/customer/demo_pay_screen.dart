import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../seed.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// TEST ONLY: a pretend FPX / card payment page. No real money, no gateway.
/// Replaced by the real ToyyibPay page when kDemoPayments is false.
class DemoPayScreen extends StatefulWidget {
  final String orderId;
  const DemoPayScreen({super.key, required this.orderId});

  @override
  State<DemoPayScreen> createState() => _DemoPayScreenState();
}

class _DemoPayScreenState extends State<DemoPayScreen> {
  static const _banks = ['Maybank2u', 'CIMB Clicks', 'Public Bank', 'RHB Now', 'Bank Islam', 'Test Bank'];
  String _bank = _banks.first;
  bool _busy = false;
  bool _fail = false;

  Future<void> _pay(bool succeed) async {
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 1400)); // pretend to talk to the bank
    if (!mounted) return;
    if (!succeed) {
      setState(() {
        _busy = false;
        _fail = true;
      });
      return;
    }
    final err = await context.read<AppState>().demoPay(widget.orderId);
    if (!mounted) return;
    if (err != null) {
      setState(() => _busy = false);
      toast(context, err);
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final o = context.watch<AppState>().orderById(widget.orderId);
    final card = o?.payment == kPayCard;
    return Scaffold(
      appBar: AppBar(title: const Text('Demo payment')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Brand.warnSoft, borderRadius: BorderRadius.circular(12)),
          child: const Row(children: [
            Icon(Icons.science_outlined, color: Brand.warn),
            SizedBox(width: 8),
            Expanded(
                child: Text('TEST MODE: this is a pretend payment. No real money is taken.',
                    style: TextStyle(fontWeight: FontWeight.w700))),
          ]),
        ),
        const SizedBox(height: 20),
        Text(o == null ? '' : 'Order #${o.number}', style: const TextStyle(color: Brand.grey)),
        Text(o == null ? '' : money(o.total),
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
        const SizedBox(height: 20),
        if (card) ...[
          const TextField(
              enabled: false,
              decoration: InputDecoration(labelText: 'Card number', hintText: '4242 4242 4242 4242')),
          const SizedBox(height: 12),
          const Row(children: [
            Expanded(
                child: TextField(
                    enabled: false, decoration: InputDecoration(labelText: 'MM/YY', hintText: '12/30'))),
            SizedBox(width: 12),
            Expanded(
                child: TextField(
                    enabled: false, decoration: InputDecoration(labelText: 'CVV', hintText: '123'))),
          ]),
        ] else
          DropdownButtonFormField<String>(
            initialValue: _bank,
            decoration: const InputDecoration(labelText: 'Choose your bank (FPX)'),
            items: [for (final b in _banks) DropdownMenuItem(value: b, child: Text(b))],
            onChanged: (v) => setState(() => _bank = v ?? _bank),
          ),
        if (_fail)
          const Padding(
            padding: EdgeInsets.only(top: 14),
            child: Text('Payment failed (simulated). Your order is still unpaid; try again.',
                style: TextStyle(color: Brand.danger, fontWeight: FontWeight.w700)),
          ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : () => _pay(true),
          child: _busy
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: Brand.white))
              : const Text('Pay (simulate success)'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: _busy ? null : () => _pay(false),
          child: const Text('Simulate failed payment'),
        ),
      ]),
    );
  }
}
