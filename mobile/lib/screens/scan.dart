import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../api.dart';
import '../i18n.dart';
import '../state.dart';
import '../widgets.dart';
import 'tx_detail.dart';

/// Scan the QR on a gold challan to open (and approve) its ledger entry.
class ScanScreen extends StatefulWidget {
  final bool active;
  final bool showHeader;
  const ScanScreen({super.key, required this.active, this.showHeader = true});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool _handling = false;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling || !widget.active) return;
    final raw = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
    if (raw == null) return;
    if (!raw.startsWith('CLEARKARAT|')) {
      toast(context, t('not_clearkarat'));
      return;
    }
    _handling = true;
    try {
      final r = await AppState.instance.api.get('/scan/${Uri.encodeComponent(raw)}');
      final id = (r['data'] as Map)['id'] as int;
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TxDetailScreen(id: id)));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      await Future<void>.delayed(const Duration(seconds: 1));
      _handling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Only build the camera while this tab is visible, so it is released otherwise.
    if (!widget.active) return const SizedBox.shrink();
    final camera = Stack(children: [
      MobileScanner(onDetect: _onDetect),
      Center(
        child: Container(
          width: 240,
          height: 240,
          decoration: BoxDecoration(border: Border.all(color: accent, width: 4), borderRadius: BorderRadius.circular(22)),
        ),
      ),
      Positioned(
        left: 24,
        right: 24,
        bottom: 32,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .65), borderRadius: BorderRadius.circular(12)),
          child: Text(t('scan_hint'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16)),
        ),
      ),
    ]);
    if (!widget.showHeader) return camera;
    return Column(children: [
      Container(
        width: double.infinity,
        color: brand,
        padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 14, 16, 16),
        child: Row(children: [
          const Icon(Icons.qr_code_scanner, color: Colors.white, size: 28),
          const SizedBox(width: 12),
          Text(t('scan_title'), style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w600)),
        ]),
      ),
      Expanded(child: camera),
    ]);
  }
}
