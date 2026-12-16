import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../offline.dart';
import '../state.dart';
import '../widgets.dart';
import 'home.dart';

/// One partner's khata: balance, seal check, every entry, and the red/green Gave / Got buttons.
class PartyScreen extends StatefulWidget {
  final Partner partner;
  const PartyScreen({super.key, required this.partner});

  @override
  State<PartyScreen> createState() => _PartyScreenState();
}

class _PartyScreenState extends State<PartyScreen> {
  late Partner _partner = widget.partner;
  List<Tx>? _txs;
  Map<String, dynamic>? _chain;
  String? _error;
  int _seenVersion = -1;

  int get _id => _partner.person.id;

  Future<void> _load() async {
    try {
      final txs = await fetchCached('/transactions', query: {'partner_id': '$_id', 'limit': '100'});
      final p = await fetchCached('/partners');
      Map<String, dynamic>? chain;
      try {
        final v = await AppState.instance.api.get('/ledger/verify', {'partner_id': '$_id'});
        chain = Map<String, dynamic>.from(v['data'] as Map);
      } catch (_) {} // offline: just skip the seal check
      if (!mounted) return;
      setState(() {
        _txs = (txs['data'] as List).map((j) => Tx.fromJson(Map<String, dynamic>.from(j as Map))).toList();
        final fresh = (p['data'] as List).map((j) => Partner.fromJson(Map<String, dynamic>.from(j as Map))).where((x) => x.person.id == _id);
        if (fresh.isNotEmpty) _partner = fresh.first;
        _chain = chain;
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
        final isJ = isJewellerUser;
        final p = _partner;
        final settled = p.balanceG.abs() < 0.0005;
        // Left button = gold leaves you (red), right = gold comes to you (green)
        final gaveType = isJ ? 'issue' : 'return';
        final gotType = isJ ? 'return' : 'issue';

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: Colors.white24,
                child: Text(p.person.display.characters.first.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.person.display, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  Text('+91 ${p.person.phone}', style: const TextStyle(fontSize: 13, color: Colors.white70)),
                ]),
              ),
            ]),
          ),
          body: Column(children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: EdgeInsets.zero, children: [
                  Container(
                    color: brand,
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                      child: Column(children: [
                        Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(settled ? t('settled') : '${t('fine')} ${t(isJ ? 'karigar_has' : 'you_have')}', style: const TextStyle(color: muted, fontSize: 14)),
                              const SizedBox(height: 4),
                              Text(grams(p.balanceG), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: settled ? got : gold)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text('${t('wastage')} ${t('agreed')}', style: const TextStyle(color: muted, fontSize: 12)),
                            Text('${p.defaultWastagePercent}%', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink)),
                          ]),
                        ]),
                        if (_chain != null) ...[
                          const Divider(height: 24, color: line),
                          _ChainLine(chain: _chain!),
                        ],
                      ]),
                    ),
                  ),
                  // Column headings, like the "You gave / You got" columns of a paper khata
                  Container(
                    color: const Color(0xFFF7F8FA),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(children: [
                      Expanded(child: Text(t('entries_with').toUpperCase(), style: const TextStyle(color: muted, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: .6))),
                      Text('${t('gave')} / ${t('got')}', style: const TextStyle(color: muted, fontWeight: FontWeight.w700, fontSize: 12)),
                    ]),
                  ),
                  if (_error != null && _txs == null) Padding(padding: const EdgeInsets.all(20), child: Text(_error!, style: const TextStyle(color: gave))),
                  if (_txs == null && _error == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                  if (_txs != null && _txs!.isEmpty) EmptyState(icon: Icons.receipt_long_outlined, text: t('no_entries')),
                  ...?_txs?.map((tx) => TxTile(tx, showPartner: false, onTap: () => openTx(context, tx.id))),
                  const SizedBox(height: 16),
                ]),
              ),
            ),
            // Red / green action pair pinned to the bottom
            Container(
              decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, -2))]),
              padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.of(context).padding.bottom),
              child: Row(children: [
                Expanded(child: _actionButton(t(isJ ? 'btn_issue_j' : 'btn_return_k'), gave, Icons.north_east, gaveType)),
                const SizedBox(width: 12),
                Expanded(child: _actionButton(t(isJ ? 'btn_return_j' : 'btn_issue_k'), got, Icons.south_west, gotType)),
              ]),
            ),
          ]),
        );
      },
    );
  }

  Widget _actionButton(String label, Color color, IconData icon, String type) => FilledButton.icon(
        onPressed: () => openNewEntry(context, partnerId: _id, type: type),
        icon: Icon(icon, size: 20),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        style: FilledButton.styleFrom(backgroundColor: color, minimumSize: const Size.fromHeight(54), textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .4)),
      );
}

/// "🔒 12 sealed entries, none changed" (or a red warning if the hash chain is broken).
class _ChainLine extends StatelessWidget {
  final Map<String, dynamic> chain;
  const _ChainLine({required this.chain});

  @override
  Widget build(BuildContext context) {
    final ok = chain['valid'] == true;
    final n = (chain['entries'] ?? chain['checked'] ?? 0) as num;
    return Row(children: [
      Icon(ok ? Icons.verified_user : Icons.gpp_bad, color: ok ? got : gave, size: 20),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          ok ? '$n ${t('verify_ok')}' : '${t('verify_bad')} ${chain['broken_code'] ?? '#${chain['broken_at']}'}',
          style: TextStyle(color: ok ? got : gave, fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
    ]);
  }
}
