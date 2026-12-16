import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../offline.dart';
import '../state.dart';
import '../widgets.dart';

/// Entries tab: "For you" (approve or reject) and "All entries", plus anything still waiting to sync.
class EntriesScreen extends StatefulWidget {
  const EntriesScreen({super.key});

  @override
  State<EntriesScreen> createState() => _EntriesScreenState();
}

class _EntriesScreenState extends State<EntriesScreen> {
  List<Tx>? _mine;
  List<Tx>? _all;
  List<Map<String, dynamic>> _outbox = [];
  String? _error;
  int _seenVersion = -1;
  int _tab = 0;

  Future<void> _load() async {
    try {
      final pending = await fetchCached('/transactions', query: {'needs_my_action': '1'});
      final amendments = await fetchCached('/amendments', query: {'needs_my_action': '1'});
      final all = await fetchCached('/transactions', query: {'limit': '60'});
      final mine = (pending['data'] as List).map((j) => Tx.fromJson(Map<String, dynamic>.from(j as Map))).toList();
      // Approved entries that have a correction waiting for me
      for (final a in (amendments['data'] as List)) {
        final id = (a as Map)['transaction_id'] as int;
        try {
          final r = await fetchCached('/transactions/$id');
          mine.add(Tx.fromJson(Map<String, dynamic>.from(r['data'] as Map)));
        } catch (_) {}
      }
      final outbox = await LocalDb.instance.outbox();
      if (!mounted) return;
      AppState.instance.setPending(mine.length);
      setState(() {
        _mine = mine;
        _all = (all['data'] as List).map((j) => Tx.fromJson(Map<String, dynamic>.from(j as Map))).toList();
        _outbox = outbox;
        _error = null;
      });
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
        final items = _tab == 0 ? _mine : _all;
        final n = _mine?.length ?? 0;
        return RefreshIndicator(
          onRefresh: () async {
            await SyncService.pushOutbox();
            await _load();
          },
          child: ListView(padding: EdgeInsets.zero, children: [
            Container(
              color: brand,
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 14, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.receipt_long, color: Colors.white, size: 28),
                  const SizedBox(width: 12),
                  Text(t('tab_entries'), style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 18),
                HeaderTabs(
                  labels: ['${t('tab_for_you').toUpperCase()}${n > 0 ? ' ($n)' : ''}', t('tab_all').toUpperCase()],
                  index: _tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
              ]),
            ),
            if (_outbox.isNotEmpty) _outboxCard(),
            if (_error != null && items == null) Padding(padding: const EdgeInsets.all(20), child: Text(_error!, style: const TextStyle(color: gave))),
            if (items == null && _error == null) const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
            if (items != null && items.isEmpty)
              _tab == 0
                  ? EmptyState(icon: Icons.verified, text: t('nothing_pending'), color: got)
                  : EmptyState(icon: Icons.receipt_long_outlined, text: t('no_entries')),
            if (items != null && items.isNotEmpty) const SizedBox(height: 8),
            ...?items?.map((tx) => TxTile(tx, onTap: () => openTx(context, tx.id))),
            const SizedBox(height: 110),
          ]),
        );
      },
    );
  }

  Widget _outboxCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      decoration: BoxDecoration(color: const Color(0xFFFFF7E6), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF5D08A))),
      child: Column(children: [
        ListTile(
          leading: const Icon(Icons.cloud_upload_outlined, color: warn),
          title: Text('${_outbox.length} ${t('to_sync')}', style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: TextButton(
            onPressed: () async {
              final n = await SyncService.pushOutbox();
              await _load();
              if (mounted && n > 0) toast(context, t('sent'));
            },
            child: Text(t('sync_now')),
          ),
        ),
        for (final o in _outbox)
          ListTile(
            dense: true,
            title: Text('${typeLabel(o['type'] as String)} · ${grams((o['gross_weight_g'] as num).toDouble())}'),
            subtitle: o['_error'] == null ? null : Text(o['_error'] as String, style: const TextStyle(color: gave)),
            trailing: o['_error'] == null
                ? const Icon(Icons.schedule, size: 18, color: warn)
                : IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await LocalDb.instance.discard(o['client_uuid'] as String);
                      _load();
                    },
                  ),
          ),
      ]),
    );
  }
}
