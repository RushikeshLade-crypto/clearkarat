import 'package:flutter/material.dart';

import 'i18n.dart';
import 'models.dart';
import 'screens/tx_detail.dart';
import 'state.dart';
import 'theme.dart';

export 'theme.dart';

bool get isJewellerUser => AppState.instance.me?.isJeweller ?? false;

/// Logo + wordmark used in headers.
class BrandMark extends StatelessWidget {
  final bool light;
  const BrandMark({super.key, this.light = false});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(8)),
        child: const Icon(Icons.diamond_outlined, color: brandDark, size: 22),
      ),
      const SizedBox(width: 10),
      Text('ClearKarat', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: light ? Colors.white : brand, letterSpacing: -.3)),
    ]);
  }
}

/// "English ⌄" chip in the header that opens the language screen.
class LangChip extends StatelessWidget {
  final VoidCallback onTap;
  const LangChip({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = appLanguages.where((l) => l.code == AppState.instance.lang).firstOrNull?.name ?? 'English';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(name, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500)),
          const Icon(Icons.keyboard_arrow_down, color: Colors.white),
        ]),
      ),
    );
  }
}

/// Round avatar with the first letter of a name, colour picked from the name.
class InitialAvatar extends StatelessWidget {
  final String name;
  final double radius;
  const InitialAvatar(this.name, {super.key, this.radius = 22});

  static const _colors = [Color(0xFF0B4EA2), Color(0xFF7C3AED), Color(0xFF0E7490), Color(0xFFA0124E), Color(0xFF15803D), Color(0xFFB45309)];

  @override
  Widget build(BuildContext context) {
    final c = _colors[name.codeUnits.fold<int>(0, (s, u) => s + u) % _colors.length];
    return CircleAvatar(
      radius: radius,
      backgroundColor: c.withValues(alpha: .12),
      child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(), style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: radius * .85)),
    );
  }
}

/// The big rounded action button at the bottom right ("+ NEW ENTRY").
class PillButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Color color;
  const PillButton({super.key, required this.label, required this.icon, required this.onPressed, this.color = cta});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      heroTag: label,
      onPressed: onPressed,
      backgroundColor: color,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: const StadiumBorder(),
      extendedPadding: const EdgeInsets.symmetric(horizontal: 26),
      icon: Icon(icon, size: 28),
      label: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
    );
  }
}

/// Blue header with the white summary card hanging off its bottom edge.
class SummaryHeader extends StatelessWidget {
  final Widget top;
  final List<SummaryCell> cells;
  final String? stripLabel;
  final IconData stripIcon;
  final VoidCallback? onStrip;
  const SummaryHeader({super.key, required this.top, required this.cells, this.stripLabel, this.stripIcon = Icons.picture_as_pdf_outlined, this.onStrip});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: brand,
      padding: EdgeInsets.fromLTRB(14, MediaQuery.of(context).padding.top + 8, 14, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        top,
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            IntrinsicHeight(
              child: Row(children: [
                for (var i = 0; i < cells.length; i++) ...[
                  if (i > 0) const VerticalDivider(width: 1, indent: 14, endIndent: 14, color: line),
                  Expanded(child: cells[i]),
                ],
              ]),
            ),
            if (stripLabel != null)
              Material(
                color: brandSoft,
                child: InkWell(
                  onTap: onStrip,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(stripIcon, color: brand, size: 22),
                      const SizedBox(width: 8),
                      Text(stripLabel!, style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 16)),
                      const Icon(Icons.chevron_right, color: brand),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

class SummaryCell extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final VoidCallback? onTap;
  const SummaryCell({super.key, required this.label, required this.value, this.color = ink, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(children: [
          Text(label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(color: muted, fontSize: 14)),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.w800))),
        ]),
      ),
    );
  }
}

/// White tabs on the blue header with a gold underline, like CUSTOMERS / SUPPLIERS.
class HeaderTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const HeaderTabs({super.key, required this.labels, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 0; i < labels.length; i++)
        Padding(
          padding: const EdgeInsets.only(right: 26),
          child: InkWell(
            onTap: () => onChanged(i),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(labels[i],
                  style: TextStyle(
                    color: i == index ? Colors.white : Colors.white70,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .4,
                  )),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 4,
                width: i == index ? 56 : 0,
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(4)),
              ),
            ]),
          ),
        ),
    ]);
  }
}

class StatusChip extends StatelessWidget {
  final Tx tx;
  const StatusChip(this.tx, {super.key});

  @override
  Widget build(BuildContext context) {
    final (String label, Color fg, Color bg, IconData icon) = tx.supersededById != null
        ? (t('corrected'), muted, const Color(0xFFF1F2F4), Icons.history)
        : switch (tx.status) {
            'approved' => (t('approved'), got, const Color(0xFFE7F5EC), Icons.verified),
            'pending' => (t('pending'), warn, const Color(0xFFFEF3C7), Icons.schedule),
            'rejected' => (t('rejected'), gave, const Color(0xFFFDECEC), Icons.cancel),
            _ => (t('draft'), muted, const Color(0xFFF1F2F4), Icons.edit),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: fg),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

String typeLabel(String type) {
  return switch (type) {
    'issue' => t(isJewellerUser ? 'issue_j' : 'issue'),
    'return' => t(isJewellerUser ? 'return_j' : 'return'),
    _ => t('reversal'),
  };
}

/// From the user's side: did gold go out (gave) or come in (got)?
bool userGave(String type) => isJewellerUser ? type == 'issue' : type == 'return';

String partnerName(Tx tx) => isJewellerUser ? tx.karigar.name : tx.jeweller.display;

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "16 Dec, 8:26 PM" in the phone's local time.
String shortDate(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${d.day} ${_months[d.month - 1]}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// One ledger entry as a list row: who, what, when on the left; grams on the right in red or green.
class TxTile extends StatelessWidget {
  final Tx tx;
  final VoidCallback onTap;
  final bool showPartner;
  const TxTile(this.tx, {super.key, required this.onTap, this.showPartner = true});

  @override
  Widget build(BuildContext context) {
    final out = userGave(tx.type);
    final reversal = tx.type == 'reversal';
    final color = reversal ? muted : (out ? gave : got);
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: line))),
          child: Row(children: [
            showPartner
                ? InitialAvatar(partnerName(tx))
                : CircleAvatar(
                    radius: 22,
                    backgroundColor: color.withValues(alpha: .1),
                    child: Icon(reversal ? Icons.undo : (out ? Icons.north_east : Icons.south_west), color: color),
                  ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(showPartner ? partnerName(tx) : typeLabel(tx.type),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
                const SizedBox(height: 2),
                Text(showPartner ? typeLabel(tx.type) : '${tx.purityLabel} · ${tx.code.replaceFirst('CK-', '')}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  StatusChip(tx),
                  Text(shortDate(tx.createdAt), style: const TextStyle(color: muted, fontSize: 12)),
                  if (tx.wastageExceeds) const Icon(Icons.warning_amber_rounded, size: 16, color: warn),
                ]),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(grams(tx.fineG), style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(reversal ? t('corrected') : t(out ? 'gave' : 'got'), style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Grey "nothing here" block with an icon.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const EmptyState({super.key, required this.icon, required this.text, this.color = muted});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(children: [
        Icon(icon, size: 60, color: color),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: muted)),
      ]),
    );
  }
}

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (_, __) => AppState.instance.offline
          ? Container(
              width: double.infinity,
              color: const Color(0xFFFEF3C7),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                const Icon(Icons.cloud_off, size: 18, color: warn),
                const SizedBox(width: 8),
                Expanded(child: Text(t('offline'), style: const TextStyle(color: warn, fontWeight: FontWeight.w600))),
              ]),
            )
          : const SizedBox.shrink(),
    );
  }
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

void openTx(BuildContext context, int id) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => TxDetailScreen(id: id)));
}

Future<String?> askText(BuildContext context, String title, {String hint = ''}) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true, decoration: InputDecoration(hintText: hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('✕')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('OK')),
      ],
    ),
  );
}
