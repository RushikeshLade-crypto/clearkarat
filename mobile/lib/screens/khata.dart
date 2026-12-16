import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../offline.dart';
import '../state.dart';
import '../widgets.dart';
import 'language.dart';
import 'party.dart';
import 'report.dart';

/// Home tab: who holds how much gold, what is waiting for you, and open orders.
class KhataScreen extends StatefulWidget {
  final VoidCallback onOpenEntries;
  const KhataScreen({super.key, required this.onOpenEntries});

  @override
  State<KhataScreen> createState() => _KhataScreenState();
}

class _KhataScreenState extends State<KhataScreen> {
  List<Partner>? _partners;
  List<Map<String, dynamic>>? _orders;
  String? _error;
  int _seenVersion = -1;
  int _tab = 0;
  String _query = '';

  Future<void> _load() async {
    try {
      final p = await fetchCached('/partners');
      final o = await fetchCached('/jobs', query: {'status': 'open'});
      final pending = await fetchCached('/transactions', query: {'needs_my_action': '1'});
      final amendments = await fetchCached('/amendments', query: {'needs_my_action': '1'});
      if (!mounted) return;
      AppState.instance.setPending((pending['data'] as List).length + (amendments['data'] as List).length);
      setState(() {
        _partners = (p['data'] as List).map((j) => Partner.fromJson(Map<String, dynamic>.from(j as Map))).toList();
        _orders = (o['data'] as List).map((j) => Map<String, dynamic>.from(j as Map)).toList();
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
        final state = AppState.instance;
        if (_seenVersion != state.version) {
          _seenVersion = state.version;
          WidgetsBinding.instance.addPostFrameCallback((_) => _load());
        }
        final isJ = isJewellerUser;
        final total = _partners?.fold<double>(0, (s, p) => s + p.balanceG) ?? 0;
        final me = state.me;

        return RefreshIndicator(
          onRefresh: () async {
            await SyncService.pushOutbox();
            await _load();
          },
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: SummaryHeader(
                top: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.menu_book_rounded, color: Colors.white, size: 30),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(me?.display ?? t('app'),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w600)),
                    ),
                    LangChip(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LanguageScreen()))),
                  ]),
                  const SizedBox(height: 16),
                  HeaderTabs(labels: [t(isJ ? 'karigars' : 'jewellers'), t('orders')], index: _tab, onChanged: (i) => setState(() => _tab = i)),
                ]),
                cells: [
                  SummaryCell(label: t(isJ ? 'karigars_hold' : 'you_hold'), value: grams(total), color: gold),
                  SummaryCell(
                    label: t('waiting'),
                    value: '${state.pendingCount}',
                    color: state.pendingCount > 0 ? warn : got,
                    onTap: widget.onOpenEntries,
                  ),
                ],
                stripLabel: t('reports'),
                onStrip: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReportScreen())),
              ),
            ),
            if (_error != null && _partners == null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: gave)),
                    TextButton(onPressed: _load, child: Text(t('retry'))),
                  ]),
                ),
              ),
            if (_partners == null && _error == null)
              const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))),
            if (_tab == 0) ..._partnerSlivers(isJ, state.pendingCount) else ..._orderSlivers(),
            const SliverToBoxAdapter(child: SizedBox(height: 110)), // room for the pill button
          ]),
        );
      },
    );
  }

  List<Widget> _partnerSlivers(bool isJ, int pending) {
    final all = _partners;
    if (all == null) return const [];
    final q = _query.toLowerCase();
    final list = q.isEmpty
        ? all
        : all.where((p) => p.person.display.toLowerCase().contains(q) || (p.person.nameLocal ?? '').contains(_query) || p.person.phone.contains(q)).toList();
    return [
      if (pending > 0)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Material(
              color: const Color(0xFFFFF7E6),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: widget.onOpenEntries,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF5D08A))),
                  child: Row(children: [
                    const CircleAvatar(radius: 20, backgroundColor: Color(0xFFFDE7B0), child: Icon(Icons.notifications_active, color: warn)),
                    const SizedBox(width: 12),
                    Expanded(child: Text('$pending ${t('n_waiting')}', style: const TextStyle(fontWeight: FontWeight.w600, color: ink))),
                    Text(t('view'), style: const TextStyle(color: brand, fontWeight: FontWeight.w700)),
                    const Icon(Icons.chevron_right, color: brand),
                  ]),
                ),
              ),
            ),
          ),
        ),
      if (all.length > 3)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: t(isJ ? 'search_k' : 'search_j'),
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: line)),
              ),
            ),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 10)),
      if (all.isEmpty) SliverToBoxAdapter(child: EmptyState(icon: Icons.group_add_outlined, text: t('no_partners'))),
      SliverList.builder(
        itemCount: list.length,
        itemBuilder: (context, i) => _PartnerRow(
          partner: list[i],
          isJ: isJ,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PartyScreen(partner: list[i]))),
        ),
      ),
    ];
  }

  List<Widget> _orderSlivers() {
    final orders = _orders;
    if (orders == null) return const [];
    if (orders.isEmpty) return [SliverToBoxAdapter(child: EmptyState(icon: Icons.inventory_2_outlined, text: t('no_orders')))];
    return [
      const SliverToBoxAdapter(child: SizedBox(height: 10)),
      SliverList.builder(itemCount: orders.length, itemBuilder: (context, i) => OrderCard(order: orders[i])),
    ];
  }
}

class _PartnerRow extends StatelessWidget {
  final Partner partner;
  final bool isJ;
  final VoidCallback onTap;
  const _PartnerRow({required this.partner, required this.isJ, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = partner;
    final settled = p.balanceG.abs() < 0.0005;
    final sub = [
      if (p.person.nameLocal != null && p.person.nameLocal!.isNotEmpty) p.person.nameLocal!,
      '${t('wastage')} ${p.defaultWastagePercent}%',
      if (p.openJobs > 0) '${p.openJobs} ${t('open_orders')}',
    ].join(' · ');
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: line))),
          child: Row(children: [
            Badge(
              isLabelVisible: p.pendingEntries > 0,
              backgroundColor: warn,
              label: Text('${p.pendingEntries}'),
              child: InitialAvatar(p.person.display, radius: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.person.display, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink)),
                const SizedBox(height: 3),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 13)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(settled ? '0 g' : grams(p.balanceG), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: settled ? got : gold)),
              const SizedBox(height: 2),
              Text(settled ? t('settled') : t(isJ ? 'karigar_has' : 'you_have'), style: const TextStyle(color: muted, fontSize: 12)),
            ]),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: Color(0xFFB0B7C3)),
          ]),
        ),
      ),
    );
  }
}

/// Customer order with its delivery risk: coloured label, days left and how much work is back.
class OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  const OrderCard({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final risk = Map<String, dynamic>.from((order['risk'] ?? const {}) as Map);
    final level = (risk['level'] ?? 'on_track') as String;
    final days = risk['days_left'] as num?;
    final progress = ((risk['progress'] ?? 0) as num).toDouble().clamp(0, 100) / 100;
    final color = switch (level) {
      'overdue' => gave,
      'high' => const Color(0xFFDC2626),
      'medium' => warn,
      'done' => muted,
      _ => got,
    };
    final partner = Map<String, dynamic>.from(((isJewellerUser ? order['karigar'] : order['jeweller']) ?? const {}) as Map);
    final partnerLabel = (partner['business_name'] ?? partner['name'] ?? '') as String;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: color, width: 5), top: const BorderSide(color: line), right: const BorderSide(color: line), bottom: const BorderSide(color: line)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text((order['item_description'] ?? '') as String,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(20)),
            child: Text(t('risk_$level'), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ]),
        const SizedBox(height: 4),
        Text('${order['code']} · ${order['customer_name'] ?? ''} · $partnerLabel', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 13)),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: progress.toDouble(), minHeight: 7, color: color, backgroundColor: const Color(0xFFEEF0F3)),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Text('${(progress * 100).round()}% ${t('work_back')}', style: const TextStyle(color: muted, fontSize: 12)),
          const Spacer(),
          if (order['due_date'] != null)
            Text(
              days == null ? '${t('due')} ${order['due_date']}' : (days < 0 ? t('risk_overdue') : '$days ${t('days_left')}'),
              style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
            ),
        ]),
      ]),
    );
  }
}
