import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'table_qr_screen.dart';

/// CEO only: every branch at a glance, switch which branch you are viewing, add / edit
/// branches and appoint managers and staff.
class BranchesScreen extends StatelessWidget {
  const BranchesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Branches'), actions: [
        IconButton(
          tooltip: 'Appoint manager / staff',
          icon: const Icon(Icons.manage_accounts_outlined),
          onPressed: () => showAssignRoleDialog(context),
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const BranchEditorScreen())),
        icon: const Icon(Icons.add_business_outlined),
        label: const Text('New branch'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: [
          Row(children: [
            Expanded(
                child: StatTile('All branches today', money(s.companySalesToday), dark: true)),
            const SizedBox(width: 12),
            Expanded(child: StatTile('Branches', '${s.branches.length}')),
          ]),
          const SizedBox(height: 16),
          if (s.branches.isEmpty)
            const EmptyState(Icons.store_mall_directory_outlined, 'No branches yet',
                subtitle: 'Opening the app as the CEO creates the Main branch automatically.'),
          for (final b in s.branches)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                onTap: () {
                  s.selectBranch(b.id, keepCart: true);
                  toast(context, 'Now viewing ${b.name}');
                },
                outlined: s.branchId == b.id,
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        color: Brand.primarySoft, borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.storefront_outlined),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(
                          child: Text(b.name,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        ),
                        if (!b.active) ...[
                          const SizedBox(width: 6),
                          const Tag('Closed', filled: true, color: Brand.danger),
                        ],
                        if (s.branchId == b.id) ...[
                          const SizedBox(width: 6),
                          const Tag('Viewing', filled: true),
                        ],
                      ]),
                      Text(
                          'Today ${money(s.salesTodayOf(b.id))} · ${s.activeCountOf(b.id)} active orders',
                          style: const TextStyle(color: Brand.grey, fontSize: 13)),
                      if (b.address.isNotEmpty)
                        Text(b.address, style: const TextStyle(color: Brand.grey, fontSize: 12)),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'Edit',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => BranchEditorScreen(branch: b))),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
              'Tap a branch to view its orders, stock, staff and messages. '
              'Each branch has its own stock, manager and staff.',
              style: TextStyle(color: Brand.grey, fontSize: 12)),
        ],
      ),
    );
  }
}

class BranchEditorScreen extends StatefulWidget {
  final Branch? branch;
  const BranchEditorScreen({super.key, this.branch});

  @override
  State<BranchEditorScreen> createState() => _BranchEditorScreenState();
}

class _BranchEditorScreenState extends State<BranchEditorScreen> {
  late final _name = TextEditingController(text: widget.branch?.name ?? '');
  late final _address = TextEditingController(text: widget.branch?.address ?? '');
  late final _phone = TextEditingController(text: widget.branch?.phone ?? '');
  late final _hours = TextEditingController(text: widget.branch?.hours ?? '9:00 AM - 10:00 PM');
  late final _lat = TextEditingController(
      text: (widget.branch?.hasLocation ?? false) ? '${widget.branch!.lat}' : '');
  late final _lng = TextEditingController(
      text: (widget.branch?.hasLocation ?? false) ? '${widget.branch!.lng}' : '');
  late final _tables = TextEditingController(text: '${widget.branch?.tables ?? 10}');
  late bool _active = widget.branch?.active ?? true;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _address, _phone, _hours, _lat, _lng, _tables]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    final isNew = widget.branch == null;
    final lat = double.tryParse(_lat.text.trim()) ?? 0;
    final lng = double.tryParse(_lng.text.trim()) ?? 0;
    if ((lat != 0 || lng != 0) && (lat.abs() > 90 || lng.abs() > 180)) {
      toast(context, 'Latitude is -90 to 90 and longitude -180 to 180');
      return;
    }
    final b = Branch(
      id: widget.branch?.id ?? s.newBranchId(_name.text),
      name: _name.text.trim(),
      address: _address.text.trim(),
      phone: _phone.text.trim(),
      hours: _hours.text.trim(),
      lat: lat,
      lng: lng,
      tables: (int.tryParse(_tables.text.trim()) ?? 10).clamp(1, 200),
      active: _active,
    );
    setState(() => _busy = true);
    final err = await s.saveBranch(b, isNew: isNew);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      toast(context, err);
      return;
    }
    toast(context, isNew ? '${b.name} created with starting stock' : 'Saved');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.branch == null;
    return Scaffold(
      appBar: AppBar(title: Text(isNew ? 'New branch' : 'Edit branch')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Branch name')),
          const SizedBox(height: 12),
          TextField(
              controller: _address,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Address')),
          const SizedBox(height: 12),
          TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone')),
          const SizedBox(height: 12),
          TextField(
              controller: _hours, decoration: const InputDecoration(labelText: 'Opening hours')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                  controller: _lat,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Latitude')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                  controller: _lng,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Longitude')),
            ),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
                'Map pin: open Google Maps, long-press the shop, and copy the two numbers shown.',
                style: TextStyle(color: Brand.grey, fontSize: 12)),
          ),
          const SizedBox(height: 12),
          TextField(
              controller: _tables,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Number of dine-in tables')),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Open for orders', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Switch off to hide this outlet from customers.'),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
          if (!isNew) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => TableQrScreen(branch: widget.branch!))),
              icon: const Icon(Icons.qr_code_2),
              label: const Text('Table QR codes'),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: Brand.white))
                : Text(isNew ? 'Create branch' : 'Save'),
          ),
        ],
      ),
    );
  }
}

/// CEO: appoint someone (who already signed up in the app) as manager / staff of a branch.
Future<void> showAssignRoleDialog(BuildContext context) async {
  final s = context.read<AppState>();
  final email = TextEditingController();
  var role = Role.manager;
  var branch = s.branchId.isEmpty && s.branches.isNotEmpty ? s.branches.first.id : s.branchId;
  await showDialog<void>(
    context: context,
    builder: (dctx) => StatefulBuilder(
      builder: (dctx, setS) => AlertDialog(
        title: const Text('Appoint manager / staff'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Account e-mail')),
          const SizedBox(height: 12),
          DropdownButtonFormField<Role>(
            initialValue: role,
            decoration: const InputDecoration(labelText: 'Role'),
            items: const [
              DropdownMenuItem(value: Role.manager, child: Text('Branch manager')),
              DropdownMenuItem(value: Role.staff, child: Text('Staff')),
              DropdownMenuItem(value: Role.customer, child: Text('Customer (remove access)')),
            ],
            onChanged: (v) => setS(() => role = v ?? role),
          ),
          if (role != Role.customer) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: branch.isEmpty ? null : branch,
              decoration: const InputDecoration(labelText: 'Branch'),
              items: [
                for (final b in s.branches) DropdownMenuItem(value: b.id, child: Text(b.name)),
              ],
              onChanged: (v) => setS(() => branch = v ?? branch),
            ),
          ],
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final err = await s.assignRole(email.text, role, branch);
              if (!dctx.mounted) return;
              Navigator.pop(dctx);
              if (context.mounted) toast(context, err ?? 'Done. They see the new role at next login.');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
  email.dispose();
}

/// Bottom bar for the CEO: shows which branch is being viewed, tap to switch.
class CeoBranchBar extends StatelessWidget {
  const CeoBranchBar({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Material(
      color: Brand.primary,
      child: InkWell(
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (ctx) => SafeArea(
            child: ListView(shrinkWrap: true, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('View which branch?',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              ),
              for (final b in s.branches)
                ListTile(
                  leading: Icon(s.branchId == b.id ? Icons.check_circle : Icons.storefront_outlined),
                  title: Text(b.name),
                  subtitle: Text('Today ${money(s.salesTodayOf(b.id))}'),
                  onTap: () {
                    s.selectBranch(b.id, keepCart: true);
                    Navigator.pop(ctx);
                  },
                ),
            ]),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(children: [
            const Icon(Icons.storefront_outlined, size: 18, color: Brand.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(s.hasBranch ? 'Viewing: ${s.branchName}' : 'No branch yet',
                  style: const TextStyle(color: Brand.white, fontWeight: FontWeight.w700)),
            ),
            const Text('Switch', style: TextStyle(color: Brand.white)),
            const Icon(Icons.unfold_more, size: 18, color: Brand.white),
          ]),
        ),
      ),
    );
  }
}
