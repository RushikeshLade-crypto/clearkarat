import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../offline.dart';
import '../state.dart';
import '../widgets.dart';
import 'approvals.dart';

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key});

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  List<Partner>? _partners;
  List<Tx>? _txs;
  List<Map<String, dynamic>> _outbox = [];
  String? _error;
  int _seenVersion = -1;

  Future<void> _load() async {
    try {
      final p = await fetchCached('/partners');
      final t = await fetchCached('/transactions', query: {'limit': '40'});
      final o = await LocalDb.instance.outbox();
      if (!mounted) return;
      setState(() {
        _partners = (p['data'] as List).map((j) => Partner.fromJson(Map<String, dynamic>.from(j as Map))).toList();
        _txs = (t['data'] as List).map((j) => Tx.fromJson(Map<String, dynamic>.from(j as Map))).toList();
        _outbox = o;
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
        final isJ = AppState.instance.me?.isJeweller ?? false;
        final partners = _partners;
        final total = partners?.fold<double>(0, (s, p) => s + p.balanceG) ?? 0;
        return RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t(isJ ? 'karigars_hold' : 'you_hold').toUpperCase(), style: const TextStyle(color: Color(0xFFD9A441), fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: .8)),
                const SizedBox(height: 6),
                Text(grams(total), style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700)),
                Text(t('fine'), style: const TextStyle(color: Color(0xFFA89F8F))),
              ]),
            ),
            if (_error != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(_error!, style: const TextStyle(color: Color(0xFFA3392A)))),
            ...?partners?.map((p) => Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: ListTile(
                    title: Text(p.person.display, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${p.person.nameLocal ?? ''}  ·  ${t('wastage')} ${p.defaultWastagePercent}%'),
                    trailing: Text(grams(p.balanceG), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  ),
                )),
            ..._outbox.map((o) => Card(
                  color: const Color(0xFFFBEFD6),
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: ListTile(
                    leading: const Icon(Icons.cloud_upload, color: Color(0xFF8A5A00)),
                    title: Text('${typeLabel(o['type'] as String)} · ${grams((o['gross_weight_g'] as num).toDouble())}'),
                    subtitle: Text(o['_error'] as String? ?? t('to_sync')),
                    trailing: o['_error'] == null
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await LocalDb.instance.discard(o['client_uuid'] as String);
                              _load();
                            },
                          ),
                  ),
                )),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
              child: Text(t('recent'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            ...?_txs?.map((tx) => TxTile(tx, onTap: () => openTx(context, tx.id))),
          ]),
        );
      },
    );
  }
}
