import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../account_page.dart';
import '../staff/inventory_tab.dart';
import 'branches_screen.dart';
import 'dashboard_tab.dart';
import 'messages_tab.dart';
import 'staff_overview_tab.dart';

/// Shell for branch managers AND for the CEO. The CEO gets an extra "Branches" tab and a
/// bar to switch which branch is being viewed; a branch manager only ever sees their own.
class ManagerShell extends StatefulWidget {
  const ManagerShell({super.key});

  @override
  State<ManagerShell> createState() => _ManagerShellState();
}

class _ManagerShellState extends State<ManagerShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ceo = state.isCeo;
    final waiting = state.threadsAwaitingReply;
    final pending = state.pendingStaff.length;

    final pages = <Widget>[
      const DashboardTab(),
      if (ceo) const BranchesScreen(),
      InventoryTab(canEdit: state.canEditMenu),
      const StaffOverviewTab(),
      const MessagesTab(),
      const AccountPage(),
    ];
    final dests = <NavigationDestination>[
      const NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard),
          label: 'Overview'),
      if (ceo)
        const NavigationDestination(
            icon: Icon(Icons.store_mall_directory_outlined),
            selectedIcon: Icon(Icons.store_mall_directory),
            label: 'Branches'),
      NavigationDestination(
          icon: const Icon(Icons.local_cafe_outlined),
          selectedIcon: const Icon(Icons.local_cafe),
          label: ceo ? 'Menu' : 'Stock'),
      NavigationDestination(
          icon: Badge(
              isLabelVisible: pending > 0,
              label: Text('$pending'),
              child: const Icon(Icons.groups_outlined)),
          selectedIcon: const Icon(Icons.groups),
          label: 'Staff'),
      NavigationDestination(
          icon: Badge(
              isLabelVisible: waiting > 0,
              label: Text('$waiting'),
              child: const Icon(Icons.chat_bubble_outline)),
          selectedIcon: const Icon(Icons.chat_bubble),
          label: 'Messages'),
      const NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'Account'),
    ];
    if (_index >= pages.length) _index = 0;

    return Scaffold(
      body: state.isBranchManager && state.branchId.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                    'Your account is not linked to a branch yet. Ask Petrus (CEO) to assign you.',
                    textAlign: TextAlign.center),
              ),
            )
          : IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ceo) const CeoBranchBar(),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: dests,
          ),
        ],
      ),
    );
  }
}
