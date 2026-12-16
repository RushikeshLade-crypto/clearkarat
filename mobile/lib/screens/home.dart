import 'dart:async';

import 'package:flutter/material.dart';

import '../i18n.dart';
import '../offline.dart';
import '../state.dart';
import '../widgets.dart';
import 'entries.dart';
import 'entry.dart';
import 'khata.dart';
import 'more.dart';
import 'scan.dart';

/// App shell: Khata · Entries · Scan · More, with the big "+ NEW ENTRY" pill on the first two.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SyncService.pushOutbox();
    // Retry queued offline entries every 30 s and refresh pending approvals.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) async {
      final n = await SyncService.pushOutbox();
      if (n == 0) AppState.instance.changed();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      SyncService.pushOutbox();
      AppState.instance.changed();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _go(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    // Rebuild on language change and when the pending badge count moves.
    return ListenableBuilder(listenable: AppState.instance, builder: (context, _) => _build(context));
  }

  Widget _build(BuildContext context) {
    final state = AppState.instance;
    final pages = [
      KhataScreen(onOpenEntries: () => _go(1)),
      const EntriesScreen(),
      ScanScreen(active: _tab == 2),
      const MoreScreen(),
    ];
    return Scaffold(
      body: Column(children: [
        Expanded(child: IndexedStack(index: _tab, children: pages)),
        const OfflineBanner(),
      ]),
      floatingActionButton: _tab < 2
          ? PillButton(
              label: t('new_entry'),
              icon: Icons.add_circle_outline,
              onPressed: () => openNewEntry(context),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.people_outline), selectedIcon: const Icon(Icons.people), label: t('tab_khata')),
          NavigationDestination(
            icon: Badge(isLabelVisible: state.pendingCount > 0, label: Text('${state.pendingCount}'), child: const Icon(Icons.receipt_long_outlined)),
            selectedIcon: Badge(isLabelVisible: state.pendingCount > 0, label: Text('${state.pendingCount}'), child: const Icon(Icons.receipt_long)),
            label: t('tab_entries'),
          ),
          NavigationDestination(icon: const Icon(Icons.qr_code_scanner), label: t('tab_scan')),
          NavigationDestination(icon: const Icon(Icons.more_horiz), selectedIcon: const Icon(Icons.more), label: t('tab_more')),
        ],
      ),
    );
  }
}

/// Opens the new-entry page, optionally pre-filled with a partner and a direction.
Future<void> openNewEntry(BuildContext context, {int? partnerId, String? type}) {
  return Navigator.of(context).push(MaterialPageRoute(builder: (_) => EntryScreen(initialPartnerId: partnerId, initialType: type)));
}
