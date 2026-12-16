import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../api.dart';
import '../i18n.dart';
import '../models.dart';
import '../offline.dart';
import '../state.dart';
import '../widgets.dart';

/// Record a return (karigar) or issue (jeweller) by voice or by hand.
/// Without internet the entry is stored on the phone and synced later.
class EntryScreen extends StatefulWidget {
  final int? initialPartnerId;
  final String? initialType; // issue | return
  const EntryScreen({super.key, this.initialPartnerId, this.initialType});

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  final _speech = SpeechToText();
  bool _speechReady = false;
  bool _listening = false;
  String _heard = '';

  List<Partner> _partners = [];
  List<JobRef> _jobs = [];
  String _type = 'return';
  int? _partnerId;
  int? _jobId;
  int _fineness = 916;
  final _gross = TextEditingController();
  final _wastage = TextEditingController();
  final _notes = TextEditingController();
  String _source = 'manual';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType ?? ((AppState.instance.me?.isJeweller ?? false) ? 'issue' : 'return');
    _partnerId = widget.initialPartnerId;
    _loadPartners();
  }

  Future<void> _loadPartners() async {
    try {
      final p = await fetchCached('/partners');
      final j = await fetchCached('/jobs', query: {'status': 'open'});
      if (!mounted) return;
      final isJ = AppState.instance.me?.isJeweller ?? false;
      final jobs = <JobRef>[];
      for (final x in (j['data'] as List)) {
        final m = Map<String, dynamic>.from(x as Map);
        final partner = Map<String, dynamic>.from((isJ ? m['karigar'] : m['jeweller']) as Map);
        final job = JobRef.fromJson(m);
        _jobPartner[job.id] = partner['id'] as int;
        jobs.add(job);
      }
      setState(() {
        _partners = (p['data'] as List).map((x) => Partner.fromJson(Map<String, dynamic>.from(x as Map))).toList();
        _jobs = jobs;
        if (_partnerId == null && _partners.length == 1) _partnerId = _partners.first.person.id;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  final Map<int, int> _jobPartner = {};
  static const _purities = {999: '24K', 916: '22K', 875: '21K', 750: '18K', 585: '14K'};

  List<JobRef> get _partnerJobs => _jobs.where((j) => _jobPartner[j.id] == _partnerId).toList();

  Partner? get _partner => _partners.where((p) => p.person.id == _partnerId).firstOrNull;
  JobRef? get _job => _partnerJobs.where((j) => j.id == _jobId).firstOrNull;
  double get _wastagePct => _job?.agreedWastagePercent ?? _partner?.defaultWastagePercent ?? 0;

  // ---- voice
  Future<void> _toggleListen() async {
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }
    if (!_speechReady) {
      _speechReady = await _speech.initialize(onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && mounted) setState(() => _listening = false);
      });
      if (!_speechReady) {
        if (mounted) toast(context, 'Speech recognition is not available on this phone.');
        return;
      }
    }
    final locale = switch (AppState.instance.lang) { 'mr' => 'mr_IN', 'hi' || 'hn' => 'hi_IN', _ => 'en_IN' };
    setState(() {
      _listening = true;
      _heard = '';
    });
    await _speech.listen(localeId: locale, onResult: _onSpeech);
  }

  void _onSpeech(SpeechRecognitionResult r) {
    setState(() => _heard = r.recognizedWords);
    if (r.finalResult && r.recognizedWords.trim().isNotEmpty) _parse(r.recognizedWords);
  }

  Future<void> _parse(String text) async {
    try {
      final r = await AppState.instance.api.post('/ai/parse', {'text': text});
      final d = Draft.fromJson(Map<String, dynamic>.from(r['data'] as Map));
      setState(() {
        if (d.type != null) _type = d.type!;
        if (d.counterpartyId != null) _partnerId = d.counterpartyId;
        if (d.grossG != null) _gross.text = d.grossG.toString();
        if (d.fineness != null) _fineness = d.fineness!;
        if (d.wastageG != null) _wastage.text = d.wastageG.toString();
        if (d.suggestedJobId != null) _jobId = d.suggestedJobId;
        if (_notes.text.isEmpty) _notes.text = '"${d.rawText}"';
        _source = 'voice';
      });
    } on ApiException catch (e) {
      // Offline: the karigar fills the form by hand; the words stay visible.
      if (mounted) toast(context, e.message);
    }
  }

  // ---- save
  Future<void> _save() async {
    final gross = double.tryParse(_gross.text.replaceAll(',', '.'));
    if (_partnerId == null) {
      setState(() => _error = t('error_partner'));
      return;
    }
    if (gross == null || gross <= 0) {
      setState(() => _error = t('error_weight'));
      return;
    }
    final isJ = AppState.instance.me?.isJeweller ?? false;
    final wastage = double.tryParse(_wastage.text.replaceAll(',', '.'));
    final payload = <String, dynamic>{
      'client_uuid': uuidV4(),
      'type': _type,
      isJ ? 'karigar_id' : 'jeweller_id': _partnerId,
      'job_order_id': _jobId,
      'gross_weight_g': gross,
      'purity': _fineness,
      'wastage_g': _type == 'return' ? wastage : null,
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      'source': _source,
      'submit': true,
    };
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AppState.instance.api.post('/transactions', payload);
      AppState.instance.setOffline(false);
      if (mounted) toast(context, t('sent'));
      _reset();
    } on ApiException catch (e) {
      if (e.isNetwork) {
        await LocalDb.instance.queue(payload);
        AppState.instance.setOffline(true);
        if (mounted) toast(context, t('saved_offline'));
        _reset();
      } else {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _reset() {
    AppState.instance.changed();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _speech.stop();
    _gross.dispose();
    _wastage.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isJ = AppState.instance.me?.isJeweller ?? false;
    final gross = double.tryParse(_gross.text.replaceAll(',', '.')) ?? 0;
    final fine = fineOf(gross, _fineness);
    final allowed = ((fine * 1000 * _wastagePct / 100).round()) / 1000;
    final wastage = _wastage.text.isEmpty ? allowed : (double.tryParse(_wastage.text.replaceAll(',', '.')) ?? 0);
    final effect = _type == 'issue' ? fine : -(fine + wastage);
    final over = _type == 'return' && wastage > allowed + 0.0005;
    final out = userGave(_type);
    final color = out ? gave : got;

    return Scaffold(
      appBar: AppBar(title: Text(t('new_entry'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
        // Direction: two big cards, red = gold leaves you, green = gold comes to you
        Row(children: [
          Expanded(child: _typeCard(isJ ? 'issue' : 'return', t(isJ ? 'btn_issue_j' : 'btn_return_k'), gave, Icons.north_east)),
          const SizedBox(width: 12),
          Expanded(child: _typeCard(isJ ? 'return' : 'issue', t(isJ ? 'btn_return_j' : 'btn_issue_k'), got, Icons.south_west)),
        ]),
        const SizedBox(height: 14),
        // Voice
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
          child: Row(children: [
            GestureDetector(
              onTap: _toggleListen,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: _listening ? gave : brand,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: (_listening ? gave : brand).withValues(alpha: .35), blurRadius: _listening ? 18 : 8)],
                ),
                child: Icon(_listening ? Icons.stop : Icons.mic, color: Colors.white, size: 32),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_heard.isEmpty ? t('speak') : _heard, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink)),
                const SizedBox(height: 4),
                Text(t('speak_hint'), style: const TextStyle(color: muted, fontSize: 13)),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(children: [
            const Expanded(child: Divider(color: line)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(t('or_type'), style: const TextStyle(color: muted))),
            const Expanded(child: Divider(color: line)),
          ]),
        ),
        DropdownButtonFormField<int>(
          key: ValueKey('partner-$_partnerId-${_partners.length}'),
          initialValue: _partners.any((p) => p.person.id == _partnerId) ? _partnerId : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: t(isJ ? 'partner_k' : 'partner_j'), prefixIcon: const Icon(Icons.person_outline)),
          items: _partners.map((p) => DropdownMenuItem(value: p.person.id, child: Text('${p.person.display}${p.person.nameLocal != null ? ' · ${p.person.nameLocal}' : ''}'))).toList(),
          onChanged: (v) => setState(() {
            _partnerId = v;
            _jobId = null;
          }),
        ),
        const SizedBox(height: 12),
        if (_partnerJobs.isNotEmpty) ...[
          DropdownButtonFormField<int?>(
            key: ValueKey('job-$_partnerId-$_jobId'),
            initialValue: _job?.id,
            isExpanded: true,
            decoration: InputDecoration(labelText: t('order'), prefixIcon: const Icon(Icons.inventory_2_outlined)),
            items: [
              DropdownMenuItem<int?>(value: null, child: Text(t('no_order'))),
              ..._partnerJobs.map((j) => DropdownMenuItem<int?>(value: j.id, child: Text('${j.code} · ${j.item}', overflow: TextOverflow.ellipsis))),
            ],
            onChanged: (v) => setState(() => _jobId = v),
          ),
          const SizedBox(height: 12),
        ],
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: _gross,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              decoration: InputDecoration(labelText: t('gross'), suffixText: 'g'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: DropdownButtonFormField<int>(
              key: ValueKey('purity-$_fineness'),
              initialValue: _fineness,
              isExpanded: true,
              decoration: InputDecoration(labelText: t('purity')),
              items: [
                for (final e in _purities.entries) DropdownMenuItem(value: e.key, child: Text('${e.value} (${e.key})')),
                if (!_purities.containsKey(_fineness)) DropdownMenuItem(value: _fineness, child: Text('$_fineness')),
              ],
              onChanged: (v) => setState(() => _fineness = v ?? 916),
            ),
          ),
        ]),
        // Quick purity chips
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 8, children: [
            for (final e in _purities.entries.take(4))
              ChoiceChip(
                label: Text(e.value),
                selected: _fineness == e.key,
                onSelected: (_) => setState(() => _fineness = e.key),
                selectedColor: brandSoft,
                labelStyle: TextStyle(color: _fineness == e.key ? brand : ink, fontWeight: FontWeight.w600),
              ),
          ]),
        ),
        if (_type == 'return') ...[
          const SizedBox(height: 12),
          TextField(
            controller: _wastage,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: t('wastage'),
              suffixText: 'g',
              helperText: '${t('agreed')}: $_wastagePct% = ${grams(allowed)}',
              hintText: allowed.toStringAsFixed(3),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 12),
        TextField(controller: _notes, decoration: InputDecoration(labelText: t('notes'), prefixIcon: const Icon(Icons.notes))),
        const SizedBox(height: 16),
        // Live result
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: color.withValues(alpha: .06), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withValues(alpha: .35))),
          child: Column(children: [
            _row(t('fine'), grams(fine)),
            if (_type == 'return') _row(t('wastage'), grams(wastage), warn: over),
            const Divider(color: line),
            _row(t('balance_change'), '${effect >= 0 ? '+' : '−'}${grams(effect.abs())}', color: color, big: true),
            if (over)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  const Icon(Icons.warning_amber_rounded, color: warn, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: Text(t('wastage_over'), style: const TextStyle(color: warn, fontWeight: FontWeight.w700))),
                ]),
              ),
          ]),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: gave, fontSize: 15))),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : const Icon(Icons.send),
            label: Text(t('send')),
            style: FilledButton.styleFrom(backgroundColor: color, minimumSize: const Size.fromHeight(56)),
          ),
        ),
      ),
    );
  }

  Widget _typeCard(String type, String label, Color c, IconData icon) {
    final selected = _type == type;
    return Material(
      color: selected ? c : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _type = type),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: c, width: 2)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: selected ? Colors.white : c),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  textAlign: TextAlign.center, maxLines: 2, style: TextStyle(color: selected ? Colors.white : c, fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: .3)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(String k, String v, {bool warn = false, Color? color, bool big = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: const TextStyle(color: muted)),
          Text(v, style: TextStyle(fontWeight: FontWeight.w800, fontSize: big ? 20 : 16, color: warn ? const Color(0xFFB45309) : (color ?? ink))),
        ]),
      );
}
