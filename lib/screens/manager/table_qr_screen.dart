import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models.dart';
import '../../seed.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// One QR code per table. Print them (screenshot / print from your phone) and stick one on each
/// table. A customer who scans it with the phone camera lands in THE MINUM'S app, in that
/// outlet's menu, already set to Dine-in for that table.
class TableQrScreen extends StatelessWidget {
  final Branch branch;
  const TableQrScreen({super.key, required this.branch});

  @override
  Widget build(BuildContext context) {
    final tables = [for (var i = 1; i <= branch.tables; i++) '$i'];
    return Scaffold(
      appBar: AppBar(title: Text('QR codes · ${branch.name}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Customers scan the code on their table and are taken straight to the app to order '
            'for that table. They do not need to type anything.',
            style: TextStyle(color: Brand.grey),
          ),
          const SizedBox(height: 16),
          _QrCard(title: 'Outlet poster (Pickup)', subtitle: 'No table number', data: tableLink(branch.id)),
          for (final t in tables)
            _QrCard(title: 'Table $t', subtitle: branch.name, data: tableLink(branch.id, t)),
        ],
      ),
    );
  }
}

class _QrCard extends StatelessWidget {
  final String title, subtitle, data;
  const _QrCard({required this.title, required this.subtitle, required this.data});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: Column(children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
          Text(subtitle, style: const TextStyle(color: Brand.grey)),
          const SizedBox(height: 10),
          Container(
            color: Brand.white,
            padding: const EdgeInsets.all(8),
            child: QrImageView(data: data, size: 200, backgroundColor: Brand.white),
          ),
          const SizedBox(height: 6),
          SelectableText(data, style: const TextStyle(fontSize: 11, color: Brand.grey)),
        ]),
      ),
    );
  }
}
