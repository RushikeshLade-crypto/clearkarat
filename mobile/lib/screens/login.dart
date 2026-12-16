import 'package:flutter/material.dart';

import '../i18n.dart';
import '../state.dart';
import '../widgets.dart';
import 'language.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _server = TextEditingController(text: AppState.instance.server);
  final _phone = TextEditingController(text: '9000000002');
  final _password = TextEditingController(text: 'password');
  bool _busy = false;
  bool _hide = true;
  String? _error;

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppState.instance.login(_server.text, _phone.text.replaceAll(' ', ''), _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _demo(String phone) => setState(() {
        _phone.text = phone;
        _password.text = 'password';
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(children: [
        // Blue brand header with the language switch on the right
        Container(
          width: double.infinity,
          color: brand,
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 14, 12, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const BrandMark(light: true),
              const Spacer(),
              LangChip(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LanguageScreen()))),
            ]),
            const SizedBox(height: 22),
            Text(t('welcome'), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(t('tagline'), style: const TextStyle(color: Colors.white70, fontSize: 15)),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 16), children: [
            Text(t('login_sub'), style: const TextStyle(fontSize: 16, color: muted)),
            const SizedBox(height: 16),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: 1),
              decoration: InputDecoration(
                labelText: t('phone'),
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 14, right: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('🇮🇳', style: TextStyle(fontSize: 18)),
                    SizedBox(width: 6),
                    Text('+91', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ink)),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _password,
              obscureText: _hide,
              onSubmitted: (_) => _login(),
              decoration: InputDecoration(
                labelText: t('password'),
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => _hide = !_hide)),
              ),
            ),
            if (_error != null)
              Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFFDECEC), borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  const Icon(Icons.error_outline, color: gave),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_error!, style: const TextStyle(color: gave))),
                ]),
              ),
            const SizedBox(height: 22),
            Text(t('demo_accounts'), style: const TextStyle(fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ActionChip(avatar: const Icon(Icons.handyman_outlined, size: 18), label: Text('${t('partner_k')} · 9000000002'), onPressed: () => _demo('9000000002')),
              ActionChip(avatar: const Icon(Icons.storefront_outlined, size: 18), label: Text('${t('partner_j')} · 9000000001'), onPressed: () => _demo('9000000001')),
            ]),
            const SizedBox(height: 10),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                leading: const Icon(Icons.dns_outlined, color: muted),
                title: Text(t('server'), style: const TextStyle(fontSize: 14, color: muted)),
                children: [
                  TextField(controller: _server, keyboardType: TextInputType.url, decoration: const InputDecoration(helperText: 'https://your-api.onrender.com/api')),
                ],
              ),
            ),
          ]),
        ),
        // Full-width action pinned to the bottom, like the reference apps
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _login,
                style: FilledButton.styleFrom(backgroundColor: brandDark, minimumSize: const Size.fromHeight(58)),
                child: _busy ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)) : Text(t('login')),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
