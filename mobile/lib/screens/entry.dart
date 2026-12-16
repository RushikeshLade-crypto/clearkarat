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
  final VoidCallback onSaved;
  const EntryScreen({super.key, required this.onSaved});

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
    _type = (AppState.instance.me?.isJeweller ?? false) ? 'issue' : 'return';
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
        if (_partners.length == 1) _partnerId = _partners.first.person.id;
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
    final locale = switch (AppState.instance.lang) { 'mr' => 'mr_IN', 'hi' => 'hi_IN', _ => 'en_IN' };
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
    _gross.clear();
    _wastage.clear();
    _notes.clear();
    setState(() {
      _jobId = null;
      _heard = '';
      _source = 'manual';
    });
    AppState.instance.changed();
    widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final isJ = AppState.instance.me?.isJeweller ?? false;
    final gross = double.tryParse(_gross.text.replaceAll(',', '.')) ?? 0;
    final fine = fineOf(gross, _fineness);
    final allowed = ((fine * 1000 * _wastagePct / 100).round()) / 1000;
    final wastage = _wastage.text.isEmpty ? allowed : (double.tryParse(_wastage.text.replaceAll(',', '.')) ?? 0);
    final effect = _type == 'issue' ? fine : -(fine + wastage);

    return ListView(padding: const EdgeInsets.all(16), children: [
      // Voice card
      Card(
        color: goldSoft,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            GestureDetector(
              onTap: _toggleListen,
              child: CircleAvatar(
                radius: 38,
                backgroundColor: _listening ? const Color(0xFFA3392A) : gold,
                child: Icon(_listening ? Icons.stop : Icons.mic, color: Colors.white, size: 38),
              ),
            ),
            const SizedBox(height: 10),
            Text(_heard.isEmpty ? t('speak') : _heard, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(t('speak_hint'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      SegmentedButton<String>(
        segments: [
          ButtonSegment(value: 'issue', label: Text(t(isJ ? 'issue_j' : 'issue'), textAlign: TextAlign.center)),
          ButtonSegment(value: 'return', label: Text(t(isJ ? 'return_j' : 'return'), textAlign: TextAlign.center)),
        ],
        selected: {_type},
        onSelectionChanged: (s) => setState(() => _type = s.first),
      ),
      const SizedBox(height: 14),
      DropdownButtonFormField<int>(
        key: ValueKey('partner-$_partnerId-${_partners.length}'),
        initialValue: _partners.any((p) => p.person.id == _partnerId) ? _partnerId : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: t(isJ ? 'partner_k' : 'partner_j'), border: const OutlineInputBorder()),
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
          decoration: InputDecoration(labelText: t('order'), border: const OutlineInputBorder()),
          items: [
            DropdownMenuItem<int?>(value: null, child: Text(t('no_order'))),
            ..._partnerJobs.map((j) => DropdownMenuItem<int?>(value: j.id, child: Text('${j.code} · ${j.item}', overflow: TextOverflow.ellipsis))),
          ],
          onChanged: (v) => setState(() => _jobId = v),
        ),
        const SizedBox(height: 12),
      ],
      Row(children: [
        Expanded(
          child: TextField(
            controller: _gross,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            decoration: InputDecoration(labelText: t('gross'), suffixText: 'g', border: const OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: DropdownButtonFormField<int>(
            key: ValueKey('purity-$_fineness'),
            initialValue: _fineness,
            decoration: InputDecoration(labelText: t('purity'), border: const OutlineInputBorder()),
            items: [
              for (final e in _purities.entries) DropdownMenuItem(value: e.key, child: Text('${e.value} (${e.key})')),
              if (!_purities.containsKey(_fineness)) DropdownMenuItem(value: _fineness, child: Text('$_fineness')),
            ],
            onChanged: (v) => setState(() => _fineness = v ?? 916),
          ),
        ),
      ]),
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
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
      const SizedBox(height: 12),
      TextField(controller: _notes, decoration: InputDecoration(labelText: t('notes'), border: const OutlineInputBorder())),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFFEFE9DD), borderRadius: BorderRadius.circular(10)),
        child: Column(children: [
          _row(t('fine'), grams(fine)),
          if (_type == 'return') _row(t('wastage'), grams(wastage), warn: wastage > allowed + 0.0005),
          _row(t('balance_change'), '${effect >= 0 ? '+' : '−'}${grams(effect.abs())}'),
          if (_type == 'return' && wastage > allowed + 0.0005)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text('▲ ${t('wastage_over')}', style: const TextStyle(color: Color(0xFF9A3F0D), fontWeight: FontWeight.w600))),
        ]),
      ),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xFFA3392A), fontSize: 15))),
      const SizedBox(height: 16),
      FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.send), label: Text(t('send'))),
    ]);
  }

  Widget _row(String k, String v, {bool warn = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: const TextStyle(color: Colors.black54)),
          Text(v, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: warn ? const Color(0xFF9A3F0D) : ink)),
        ]),
      );
}
