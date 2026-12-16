import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../api.dart';
import '../i18n.dart';
import '../models.dart';
import '../offline.dart';
import '../state.dart';
import '../widgets.dart';

class TxDetailScreen extends StatefulWidget {
  final int id;
  const TxDetailScreen({super.key, required this.id});

  @override
  State<TxDetailScreen> createState() => _TxDetailScreenState();
}

class _TxDetailScreenState extends State<TxDetailScreen> {
  Tx? _tx;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await fetchCached('/transactions/${widget.id}');
      if (mounted) setState(() => _tx = Tx.fromJson(Map<String, dynamic>.from(r['data'] as Map)));
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _act(String path, [Map<String, dynamic>? body]) async {
    setState(() => _busy = true);
    try {
      await AppState.instance.api.post(path, body);
      AppState.instance.changed();
      await _load();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final reason = await askText(context, t('reject'), hint: t('reason'));
    if (reason != null && reason.isNotEmpty) await _act('/transactions/${widget.id}/reject', {'reason': reason});
  }

  Future<void> _requestCorrection(Tx tx) async {
    final gross = TextEditingController(text: tx.grossG.toString());
    final wastage = TextEditingController(text: tx.wastageG.toString());
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('correction')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: gross, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: t('gross'), suffixText: 'g')),
          if (tx.type == 'return')
            TextField(controller: wastage, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: t('wastage'), suffixText: 'g')),
          TextField(controller: reason, decoration: InputDecoration(labelText: t('reason'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('✕')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('OK')),
        ],
      ),
    );
    if (ok != true || reason.text.trim().isEmpty) return;
    await _act('/transactions/${tx.id}/amendments', {
      'reason': reason.text.trim(),
      'gross_weight_g': double.tryParse(gross.text),
      if (tx.type == 'return') 'wastage_g': double.tryParse(wastage.text),
    });
  }

  @override
  Widget build(BuildContext context) {
    final tx = _tx;
    return Scaffold(
      appBar: AppBar(title: Text(tx?.code ?? '…')),
      body: tx == null
          ? Center(child: _error != null ? Text(_error!) : const CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(child: Text(typeLabel(tx.type), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                StatusChip(tx),
              ]),
              const SizedBox(height: 12),
              if (tx.status == 'approved' && tx.supersededById == null)
                _banner(Icons.lock, t('locked'), const Color(0xFFE5EFE7), const Color(0xFF2C6A3C)),
              if (tx.status == 'rejected') _banner(Icons.cancel, '${t('rejected')}: ${tx.rejectedReason ?? ''}', const Color(0xFFF8E4DF), const Color(0xFFA3392A)),
              if (tx.wastageExceeds) _banner(Icons.warning_amber, t('wastage_over'), const Color(0xFFFBE3D2), const Color(0xFF9A3F0D)),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    _kv(t(AppState.instance.me?.isJeweller ?? false ? 'partner_k' : 'partner_j'), partnerName(tx)),
                    _kv(t('gross'), grams(tx.grossG), big: true),
                    _kv(t('purity'), tx.purityLabel),
                    _kv(t('fine'), grams(tx.fineG), big: true),
                    if (tx.type == 'return') _kv(t('wastage'), '${grams(tx.wastageG)}  (${t('agreed')} ${grams(tx.allowedWastageG)})'),
                    if (tx.job != null) _kv(t('order'), '${tx.job!.code} · ${tx.job!.item}'),
                    if (tx.notes != null) _kv(t('notes'), tx.notes!),
                    if (tx.sequence != null) _kv('#', '${tx.sequence} · ${tx.entryHash!.substring(0, 12)}…'),
                  ]),
                ),
              ),
              if (tx.pendingAmendment != null) _amendmentCard(tx.pendingAmendment!),
              const SizedBox(height: 12),
              if (tx.canApprove) ...[
                FilledButton.icon(
                  onPressed: _busy ? null : () => _act('/transactions/${tx.id}/approve'),
                  icon: const Icon(Icons.check_circle),
                  label: Text(t('approve')),
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2C6A3C), minimumSize: const Size.fromHeight(58)),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _reject,
                  icon: const Icon(Icons.close, color: Color(0xFFA3392A)),
                  label: Text(t('reject'), style: const TextStyle(color: Color(0xFFA3392A))),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                ),
              ],
              if (tx.canAmend)
                OutlinedButton.icon(onPressed: _busy ? null : () => _requestCorrection(tx), icon: const Icon(Icons.edit_note), label: Text(t('correction'))),
              const SizedBox(height: 20),
              Center(
                child: Column(children: [
                  QrImageView(data: tx.qrPayload, size: 180, backgroundColor: Colors.white),
                  const SizedBox(height: 4),
                  Text(tx.code, style: const TextStyle(fontFamily: 'monospace', color: Colors.black54)),
                ]),
              ),
            ]),
    );
  }

  Widget _amendmentCard(Amendment a) {
    final p = a.proposed;
    return Card(
      color: const Color(0xFFFFFAF0),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${t('correction_req')} · ${a.requestedBy}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('"${a.reason}"'),
          const SizedBox(height: 8),
          if (p['gross_weight_g'] != null) Text('${t('gross')}: ${grams((p['gross_weight_g'] as num).toDouble())}', style: const TextStyle(fontWeight: FontWeight.w600)),
          if (p['purity'] != null) Text('${t('purity')}: ${p['purity']}', style: const TextStyle(fontWeight: FontWeight.w600)),
          if (p['wastage_g'] != null) Text('${t('wastage')}: ${grams((p['wastage_g'] as num).toDouble())}', style: const TextStyle(fontWeight: FontWeight.w600)),
          if (a.canRespond) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: FilledButton(onPressed: _busy ? null : () => _act('/amendments/${a.id}/approve'), child: Text(t('agree')))),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          final reason = await askText(context, t('decline'), hint: t('reason'));
                          if (reason != null && reason.isNotEmpty) await _act('/amendments/${a.id}/reject', {'reason': reason});
                        },
                  child: Text(t('decline')),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _banner(IconData icon, String text, Color bg, Color fg) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [Icon(icon, color: fg), const SizedBox(width: 8), Expanded(child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w600)))]),
      );

  Widget _kv(String k, String v, {bool big = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 120, child: Text(k, style: const TextStyle(color: Colors.black54))),
          Expanded(child: Text(v, style: TextStyle(fontSize: big ? 18 : 15, fontWeight: big ? FontWeight.w700 : FontWeight.w500))),
        ]),
      );
}
