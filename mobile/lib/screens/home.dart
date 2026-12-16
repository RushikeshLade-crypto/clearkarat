import 'dart:async';

import 'package:flutter/material.dart';

import '../i18n.dart';
import '../offline.dart';
import '../state.dart';
import '../widgets.dart';
import 'approvals.dart';
import 'entry.dart';
import 'ledger.dart';
import 'scan.dart';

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

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    final pages = [
      const ApprovalsScreen(),
      const LedgerScreen(),
      EntryScreen(onSaved: () => setState(() => _tab = 1)),
      ScanScreen(active: _tab == 3),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          const Icon(Icons.diamond, color: Color(0xFFD9A441)),
          const SizedBox(width: 6),
          Flexible(child: Text(state.me?.name ?? t('app'), overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.translate),
            tooltip: t('language'),
            onSelected: state.setLang,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'mr', child: Text('मराठी')),
              PopupMenuItem(value: 'hi', child: Text('हिंदी')),
              PopupMenuItem(value: 'en', child: Text('English')),
            ],
          ),
          IconButton(tooltip: t('logout'), icon: const Icon(Icons.logout), onPressed: state.logout),
        ],
      ),
      body: Column(children: [
        const OfflineBanner(),
        Expanded(child: IndexedStack(index: _tab, children: pages)),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.task_alt), label: t('tab_approve')),
          NavigationDestination(icon: const Icon(Icons.menu_book), label: t('tab_ledger')),
          NavigationDestination(icon: const Icon(Icons.add_circle, color: gold), label: t('tab_new')),
          NavigationDestination(icon: const Icon(Icons.qr_code_scanner), label: t('tab_scan')),
        ],
      ),
    );
  }
}
