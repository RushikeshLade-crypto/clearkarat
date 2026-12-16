import 'package:flutter/material.dart';

import 'i18n.dart';
import 'models.dart';
import 'state.dart';

const gold = Color(0xFF7A4F0E);
const goldSoft = Color(0xFFF5EAD4);
const ink = Color(0xFF1D1914);

class StatusChip extends StatelessWidget {
  final Tx tx;
  const StatusChip(this.tx, {super.key});

  @override
  Widget build(BuildContext context) {
    final (String label, Color fg, Color bg, IconData icon) = tx.supersededById != null
        ? (t('corrected'), Colors.black54, const Color(0xFFEFE9DD), Icons.history)
        : switch (tx.status) {
            'approved' => (t('approved'), const Color(0xFF2C6A3C), const Color(0xFFE5EFE7), Icons.check_circle),
            'pending' => (t('pending'), const Color(0xFF8A5A00), const Color(0xFFFBEFD6), Icons.schedule),
            'rejected' => (t('rejected'), const Color(0xFFA3392A), const Color(0xFFF8E4DF), Icons.cancel),
            _ => (t('draft'), Colors.black54, const Color(0xFFEFE9DD), Icons.edit),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: fg),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

String typeLabel(String type) {
  final isJ = AppState.instance.me?.isJeweller ?? false;
  return switch (type) {
    'issue' => t(isJ ? 'issue_j' : 'issue'),
    'return' => t(isJ ? 'return_j' : 'return'),
    _ => t('reversal'),
  };
}

String partnerName(Tx tx) => (AppState.instance.me?.isJeweller ?? false) ? tx.karigar.name : tx.jeweller.display;

class TxTile extends StatelessWidget {
  final Tx tx;
  final VoidCallback onTap;
  const TxTile(this.tx, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isIssue = tx.type == 'issue';
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: isIssue ? goldSoft : const Color(0xFFE5EFE7),
          child: Icon(isIssue ? Icons.call_received : Icons.call_made, color: isIssue ? gold : const Color(0xFF2C6A3C)),
        ),
        title: Text('${typeLabel(tx.type)} · ${grams(tx.grossG)}', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('${partnerName(tx)} · ${tx.purityLabel}'),
            StatusChip(tx),
            if (tx.wastageExceeds) const Icon(Icons.warning_amber, size: 16, color: Color(0xFF9A3F0D)),
          ]),
        ),
        trailing: Text(tx.code.replaceFirst('CK-', ''), style: const TextStyle(fontSize: 11, color: Colors.black45)),
      ),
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
              color: const Color(0xFFFBEFD6),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                const Icon(Icons.cloud_off, size: 18, color: Color(0xFF8A5A00)),
                const SizedBox(width: 8),
                Expanded(child: Text(t('offline'), style: const TextStyle(color: Color(0xFF8A5A00)))),
              ]),
            )
          : const SizedBox.shrink(),
    );
  }
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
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
