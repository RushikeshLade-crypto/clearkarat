import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../offline.dart';
import '../state.dart';
import '../widgets.dart';
import 'tx_detail.dart';

/// Everything waiting for this user: new entries to approve and correction requests.
class ApprovalsScreen extends StatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  State<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends State<ApprovalsScreen> {
  List<Tx>? _items;
  String? _error;
  int _seenVersion = -1;

  Future<void> _load() async {
    try {
      final pending = await fetchCached('/transactions', query: {'needs_my_action': '1'});
      final amendments = await fetchCached('/amendments', query: {'needs_my_action': '1'});
      final list = (pending['data'] as List).map((j) => Tx.fromJson(Map<String, dynamic>.from(j as Map))).toList();
      // Approved entries that have a correction waiting for me
      for (final a in (amendments['data'] as List)) {
        final id = (a as Map)['transaction_id'] as int;
        try {
          final r = await fetchCached('/transactions/$id');
          list.add(Tx.fromJson(Map<String, dynamic>.from(r['data'] as Map)));
        } catch (_) {}
      }
      if (mounted) setState(() { _items = list; _error = null; });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        if (_seenVersion != AppState.instance.version) {
          _seenVersion = AppState.instance.version;
          WidgetsBinding.instance.addPostFrameCallback((_) => _load());
        }
        final items = _items;
        return RefreshIndicator(
          onRefresh: () async {
            await SyncService.pushOutbox();
            await _load();
          },
          child: ListView(padding: const EdgeInsets.symmetric(vertical: 12), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(t('needs_you'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            ),
            const _OutboxBanner(),
            if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!, style: const TextStyle(color: Color(0xFFA3392A)))),
            if (items == null && _error == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
            if (items != null && items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(40),
                child: Column(children: [
                  const Icon(Icons.verified, size: 56, color: Color(0xFF2C6A3C)),
                  const SizedBox(height: 10),
                  Text(t('nothing_pending'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                ]),
              ),
            ...?items?.map((tx) => TxTile(tx, onTap: () => openTx(context, tx.id))),
          ]),
        );
      },
    );
  }
}

class _OutboxBanner extends StatefulWidget {
  const _OutboxBanner();

  @override
  State<_OutboxBanner> createState() => _OutboxBannerState();
}

class _OutboxBannerState extends State<_OutboxBanner> {
  int _count = 0;

  Future<void> _refresh() async {
    final n = await LocalDb.instance.outboxCount();
    if (mounted && n != _count) setState(() => _count = n);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        _refresh();
        if (_count == 0) return const SizedBox.shrink();
        return Card(
          color: const Color(0xFFFBEFD6),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: ListTile(
            leading: const Icon(Icons.cloud_upload, color: Color(0xFF8A5A00)),
            title: Text('$_count ${t('to_sync')}'),
            trailing: TextButton(
              onPressed: () async {
                final n = await SyncService.pushOutbox();
                await _refresh();
                if (context.mounted && n > 0) toast(context, t('sent'));
              },
              child: Text(t('sync_now')),
            ),
          ),
        );
      },
    );
  }
}

void openTx(BuildContext context, int id) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => TxDetailScreen(id: id)));
}
