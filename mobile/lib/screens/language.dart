import 'package:flutter/material.dart';

import '../i18n.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

/// Big, tappable language cards. Shown on first launch and from More > Language.
class LanguageScreen extends StatelessWidget {
  final bool firstRun;
  const LanguageScreen({super.key, this.firstRun = false});

  static const _badge = [Color(0xFF3B82F6), Color(0xFF1D6FD8), Color(0xFF0B4EA2), Color(0xFF083B7C)];

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    return Scaffold(
      backgroundColor: page,
      appBar: firstRun
          ? AppBar(toolbarHeight: 72, automaticallyImplyLeading: false, title: const BrandMark(light: true))
          : AppBar(title: Text(t('language'))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 24), children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              child: Column(children: [
                const Text('Select your language', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink)),
                const SizedBox(height: 4),
                const Text('अपनी भाषा चुनें · तुमची भाषा निवडा', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: muted)),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 1.9,
            children: [
              for (var i = 0; i < appLanguages.length; i++)
                _LangCard(
                  lang: appLanguages[i],
                  color: _badge[i % _badge.length],
                  selected: state.langChosen && state.lang == appLanguages[i].code,
                  onTap: () async {
                    await state.setLang(appLanguages[i].code);
                    if (!firstRun && context.mounted) Navigator.of(context).pop();
                  },
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text(t('lang_later'), textAlign: TextAlign.center, style: const TextStyle(color: muted)),
        ]),
      ),
    );
  }
}

class _LangCard extends StatelessWidget {
  final AppLanguage lang;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _LangCard({required this.lang, required this.color, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: selected ? 0 : 1.5,
      shadowColor: Colors.black26,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? brand : Colors.transparent, width: 2),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: color,
              child: Text(lang.letter, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(lang.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w500, color: ink))),
            if (selected) const Icon(Icons.check_circle, color: brand, size: 22),
          ]),
        ),
      ),
    );
  }
}
