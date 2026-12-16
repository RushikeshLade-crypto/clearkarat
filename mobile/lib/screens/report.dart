import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../offline.dart';
import '../widgets.dart';

/// Month-end hisaab per partner: opening, gave, got, wastage, closing and the settlement proposal.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  static const _monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  List<Map<String, dynamic>>? _rows;
  String? _error;

  String get _key => '${_month.year}-${_month.month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _rows = null;
      _error = null;
    });
    try {
      final r = await fetchCached('/reconciliation', query: {'month': _key});
      if (mounted) setState(() => _rows = (r['data'] as List).map((x) => Map<String, dynamic>.from(x as Map)).toList());
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  void _shift(int months) {
    final next = DateTime(_month.year, _month.month + months);
    if (next.isAfter(DateTime.now())) return;
    _month = next;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final isCurrent = _month.year == DateTime.now().year && _month.month == DateTime.now().month;
    return Scaffold(
      appBar: AppBar(title: Text(t('report'))),
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          color: brand,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
          child: Row(children: [
            IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left, color: Colors.white, size: 30)),
            Expanded(
              child: Text('${_monthNames[_month.month - 1]} ${_month.year}',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
            ),
            IconButton(onPressed: isCurrent ? null : () => _shift(1), icon: Icon(Icons.chevron_right, color: isCurrent ? Colors.white30 : Colors.white, size: 30)),
          ]),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.all(20), child: Text(_error!, style: const TextStyle(color: gave))),
        if (_rows == null && _error == null) const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
        if (_rows != null && _rows!.isEmpty) EmptyState(icon: Icons.description_outlined, text: t('no_entries')),
        ...?_rows?.map((r) => _ReportCard(row: r)),
        const SizedBox(height: 24),
      ]),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final Map<String, dynamic> row;
  const _ReportCard({required this.row});

  double _g(String k) => ((row[k] ?? 0) as num).toDouble();

  @override
  Widget build(BuildContext context) {
    final partner = Map<String, dynamic>.from(row['partner'] as Map);
    final name = (partner['business_name'] ?? partner['name']) as String;
    final proposal = Map<String, dynamic>.from((row['proposal'] ?? const {}) as Map);
    final action = (proposal['action'] ?? 'settled') as String;
    final amount = ((proposal['amount_g'] ?? 0) as num).toDouble();
    final chain = Map<String, dynamic>.from((row['chain'] ?? const {}) as Map);
    final chainOk = chain['valid'] == true;
    final isJ = isJewellerUser;
    // From the user's side: jeweller gives on issue; karigar gives on return.
    final gaveG = isJ ? _g('issued_g') : _g('returned_g');
    final gotG = isJ ? _g('returned_g') : _g('issued_g');
    final excess = _g('excess_wastage_g');

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: Column(children: [
        ListTile(
          leading: InitialAvatar(name),
          title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          trailing: Icon(chainOk ? Icons.verified_user : Icons.gpp_bad, color: chainOk ? got : gave),
        ),
        const Divider(height: 1, color: line),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            _cell(t('opening'), grams(_g('opening_g')), ink),
            _cell(t('gave'), grams(gaveG), gave),
            _cell(t('got'), grams(gotG), got),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(children: [
            _cell(t('wastage'), grams(_g('wastage_g')), ink),
            _cell(t('excess_wastage'), grams(excess), excess > 0.0005 ? warn : muted),
            _cell(t('closing'), grams(_g('closing_g')), gold, bold: true),
          ]),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(color: brandSoft, borderRadius: BorderRadius.vertical(bottom: Radius.circular(14))),
          child: Row(children: [
            Icon(action == 'settled' ? Icons.check_circle : Icons.swap_horiz, color: brand),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                switch (action) {
                  'karigar_returns' => '${t('settle_karigar')}: ${grams(amount)}',
                  'jeweller_credits' => '${t('settle_jeweller')}: ${grams(amount)}',
                  _ => t('settled'),
                },
                style: const TextStyle(color: brand, fontWeight: FontWeight.w700),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _cell(String label, String value, Color color, {bool bold = false}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(color: color, fontSize: 15, fontWeight: bold ? FontWeight.w800 : FontWeight.w700))),
        ]),
      );
}
