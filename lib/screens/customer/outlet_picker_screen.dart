import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// ZUS-style outlet selector: Pickup / Dine-in switch, a map with every outlet, and a list.
/// The customer picks exactly which branch to buy from.
class OutletPickerScreen extends StatefulWidget {
  const OutletPickerScreen({super.key});

  @override
  State<OutletPickerScreen> createState() => _OutletPickerScreenState();
}

class _OutletPickerScreenState extends State<OutletPickerScreen> {
  final _map = MapController();
  late String _type;
  late String _selected;
  String _table = '';

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    _type = s.orderType;
    _selected = s.branchId;
    _table = s.tableNo;
  }

  LatLng _centerOf(List<Branch> located) {
    if (located.isEmpty) return const LatLng(3.139, 101.6869); // Kuala Lumpur
    final lat = located.fold(0.0, (a, b) => a + b.lat) / located.length;
    final lng = located.fold(0.0, (a, b) => a + b.lng) / located.length;
    return LatLng(lat, lng);
  }

  void _pick(Branch b) {
    setState(() {
      _selected = b.id;
      if (_table.isNotEmpty && (int.tryParse(_table) ?? 0) > b.tables) _table = '';
    });
    if (b.hasLocation) _map.move(LatLng(b.lat, b.lng), 15);
  }

  void _confirm() {
    final s = context.read<AppState>();
    final b = s.branchById(_selected);
    if (b == null) return;
    if (_type == 'Dine-in' && _table.isEmpty) {
      toast(context, 'Choose your table number for Dine-in');
      return;
    }
    s.selectBranch(b.id);
    s.setOrderType(_type);
    s.setTable(_type == 'Dine-in' ? _table : '');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final all = s.activeBranches;
    final located = all.where((b) => b.hasLocation).toList();
    final chosen = s.branchById(_selected);
    return Scaffold(
      appBar: AppBar(title: const Text('Choose outlet')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(children: [
              Expanded(
                child: Pill(
                    label: 'Pickup',
                    icon: Icons.shopping_bag_outlined,
                    selected: _type == 'Pickup',
                    onTap: () => setState(() => _type = 'Pickup')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Pill(
                    label: 'Dine-in',
                    icon: Icons.chair_alt_outlined,
                    selected: _type == 'Dine-in',
                    onTap: () => setState(() => _type = 'Dine-in')),
              ),
            ]),
          ),
          SizedBox(
            height: 230,
            child: located.isEmpty
                ? Container(
                    color: Brand.soft,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(24),
                    child: const Text(
                        'The map appears once outlets have a location. Pick an outlet from the list below.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Brand.grey)),
                  )
                : FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                      initialCenter: chosen != null && chosen.hasLocation
                          ? LatLng(chosen.lat, chosen.lng)
                          : _centerOf(located),
                      initialZoom: located.length > 1 ? 11 : 15,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.minums_app',
                      ),
                      MarkerLayer(markers: [
                        for (final b in located)
                          Marker(
                            point: LatLng(b.lat, b.lng),
                            width: 46,
                            height: 54,
                            alignment: Alignment.topCenter,
                            child: GestureDetector(
                              onTap: () => _pick(b),
                              child: Icon(Icons.location_on,
                                  size: b.id == _selected ? 52 : 40,
                                  color: b.id == _selected ? Brand.primary : Brand.grey),
                            ),
                          ),
                      ]),
                      const SimpleAttributionWidget(
                          source: Text('© OpenStreetMap contributors')),
                    ],
                  ),
          ),
          Expanded(
            child: all.isEmpty
                ? const EmptyState(Icons.store_mall_directory_outlined, 'No outlets yet',
                    subtitle: 'Please check again soon.')
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    itemCount: all.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _OutletCard(
                      branch: all[i],
                      selected: all[i].id == _selected,
                      onTap: () => _pick(all[i]),
                    ),
                  ),
          ),
          if (_type == 'Dine-in' && chosen != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: DropdownButtonFormField<String>(
                initialValue: _table.isEmpty ? null : _table,
                decoration: const InputDecoration(
                    labelText: 'Your table number',
                    helperText: 'Or just scan the QR code on your table.'),
                items: [
                  for (var i = 1; i <= chosen.tables; i++)
                    DropdownMenuItem(value: '$i', child: Text('Table $i')),
                ],
                onChanged: (v) => setState(() => _table = v ?? ''),
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: chosen == null ? null : _confirm,
                  child: Text(chosen == null ? 'Select an outlet' : 'Order from ${chosen.name}'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OutletCard extends StatelessWidget {
  final Branch branch;
  final bool selected;
  final VoidCallback onTap;
  const _OutletCard({required this.branch, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Brand.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? Brand.primary : Brand.line, width: selected ? 2 : 1),
        ),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: Brand.primarySoft, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.storefront_outlined),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(branch.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              if (branch.address.isNotEmpty)
                Text(branch.address, style: const TextStyle(color: Brand.grey, fontSize: 13)),
              if (branch.hours.isNotEmpty)
                Text(branch.hours, style: const TextStyle(color: Brand.grey, fontSize: 12)),
            ]),
          ),
          Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? Brand.primary : Brand.line),
        ]),
      ),
    );
  }
}
