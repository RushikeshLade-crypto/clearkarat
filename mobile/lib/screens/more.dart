import 'package:flutter/material.dart';

import '../i18n.dart';
import '../offline.dart';
import '../state.dart';
import '../widgets.dart';
import 'language.dart';
import 'report.dart';
import 'scan.dart';

/// Profile card, language, and a grid of tools.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  Future<void> _verifyAll(BuildContext context) async {
    final api = AppState.instance.api;
    final lines = <(String, bool, String)>[];
    try {
      final p = await api.get('/partners');
      for (final x in (p['data'] as List)) {
        final m = Map<String, dynamic>.from(x as Map);
        final v = await api.get('/ledger/verify', {'partner_id': '${m['id']}'});
        final c = Map<String, dynamic>.from(v['data'] as Map);
        final ok = c['valid'] == true;
        final name = (m['business_name'] ?? m['name']) as String;
        lines.add((name, ok, ok ? '${c['entries'] ?? c['checked']} ${t('verify_ok')}' : '${t('verify_bad')} ${c['broken_code'] ?? c['broken_at']}'));
      }
    } catch (e) {
      if (context.mounted) toast(context, e.toString());
      return;
    }
    if (!context.mounted) return;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 16), children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(t('verify'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
          for (final (name, ok, text) in lines)
            ListTile(
              leading: Icon(ok ? Icons.verified_user : Icons.gpp_bad, color: ok ? got : gave),
              title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(text, style: TextStyle(color: ok ? got : gave)),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final state = AppState.instance;
        final me = state.me;
        final isJ = me?.isJeweller ?? false;
        final langName = appLanguages.where((l) => l.code == state.lang).firstOrNull?.name ?? 'English';
        void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

        final tiles = <_Tool>[
          _Tool(Icons.picture_as_pdf_outlined, t('report'), const Color(0xFF0B4EA2), () => push(const ReportScreen())),
          _Tool(Icons.qr_code_scanner, t('tab_scan'), const Color(0xFF7C3AED), () => push(const _ScanPage())),
          _Tool(Icons.verified_user_outlined, t('verify'), got, () => _verifyAll(context)),
          _Tool(Icons.sync, t('sync_now'), warn, () async {
            final n = await SyncService.pushOutbox();
            state.changed();
            if (context.mounted) toast(context, n > 0 ? t('sent') : '✓');
          }),
          _Tool(Icons.translate, t('language'), const Color(0xFF0E7490), () => push(const LanguageScreen())),
          _Tool(Icons.logout, t('logout'), gave, state.logout),
        ];

        return ListView(padding: EdgeInsets.zero, children: [
          Container(
            color: brand,
            padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 14, 16, 18),
            child: Row(children: [
              const Icon(Icons.menu_book_rounded, color: Colors.white, size: 30),
              const SizedBox(width: 12),
              Expanded(child: Text(me?.display ?? t('app'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w600))),
            ]),
          ),
          // Profile card
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: brand,
                child: Text((me?.name ?? '?').characters.first.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(me?.name ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
                  if (me?.nameLocal != null) Text(me!.nameLocal!, style: const TextStyle(color: muted, fontSize: 15)),
                  const SizedBox(height: 4),
                  Text('+91 ${me?.phone ?? ''}', style: const TextStyle(color: muted)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: brandSoft, borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(isJ ? Icons.storefront : Icons.handyman, size: 15, color: brand),
                      const SizedBox(width: 5),
                      Text(t(isJ ? 'partner_j' : 'partner_k'), style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 13)),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          // Language row
          Material(
            color: Colors.white,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              leading: const Icon(Icons.translate, color: brand, size: 28),
              title: Text(t('language'), style: const TextStyle(fontSize: 18)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(langName, style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 16)),
                const Icon(Icons.chevron_right, color: muted),
              ]),
              onTap: () => push(const LanguageScreen()),
            ),
          ),
          const SizedBox(height: 10),
          // Tool grid
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: .92,
              children: tiles.map((x) => _ToolTile(tool: x)).toList(),
            ),
          ),
          const SizedBox(height: 22),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.lock_outline, size: 16, color: muted),
            const SizedBox(width: 6),
            Flexible(child: Text(t('secured'), style: const TextStyle(color: muted, fontSize: 13))),
          ]),
          const SizedBox(height: 4),
          Text('ClearKarat · ${t('app_version')} 1.1 · ${state.server}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 11)),
          const SizedBox(height: 28),
        ]);
      },
    );
  }
}

class _Tool {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _Tool(this.icon, this.label, this.color, this.onTap);
}

class _ToolTile extends StatelessWidget {
  final _Tool tool;
  const _ToolTile({required this.tool});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 1,
      shadowColor: Colors.black26,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: tool.onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircleAvatar(radius: 30, backgroundColor: tool.color.withValues(alpha: .1), child: Icon(tool.icon, color: tool.color, size: 30)),
            const SizedBox(height: 10),
            Text(tool.label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: ink)),
          ]),
        ),
      ),
    );
  }
}

class _ScanPage extends StatelessWidget {
  const _ScanPage();

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(t('scan_title'))), body: const ScanScreen(active: true, showHeader: false));
}
