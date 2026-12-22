import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../screens/customer/outlet_picker_screen.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// ZUS-style bar: "Pickup at (outlet name)  ▾". Tap it to change outlet or switch to Dine-in.
class OutletBar extends StatelessWidget {
  const OutletBar({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final has = s.hasBranch;
    final dine = s.orderType == 'Dine-in';
    final title = !has
        ? 'Choose your outlet'
        : '${s.orderType}${dine && s.tableNo.isNotEmpty ? ' · Table ${s.tableNo}' : ''} at ${s.branchName}';
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => const OutletPickerScreen())),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Brand.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Brand.line),
        ),
        child: Row(children: [
          Icon(dine ? Icons.chair_alt_outlined : Icons.storefront_outlined, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          const Icon(Icons.keyboard_arrow_down),
        ]),
      ),
    );
  }
}
