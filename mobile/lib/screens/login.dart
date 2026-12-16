import 'package:flutter/material.dart';

import '../i18n.dart';
import '../state.dart';
import '../widgets.dart';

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
  String? _error;

  Future<void> _login() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppState.instance.login(_server.text, _phone.text, _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const SizedBox(height: 24),
          Row(children: [
            const Icon(Icons.diamond, color: Color(0xFFD9A441), size: 34),
            const SizedBox(width: 8),
            Text(t('app'), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          const Text('One gold ledger, signed by both sides.', style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 24),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'mr', label: Text('मराठी')),
              ButtonSegment(value: 'hi', label: Text('हिंदी')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {state.lang},
            onSelectionChanged: (s) => state.setLang(s.first),
          ),
          const SizedBox(height: 20),
          TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('phone'), border: const OutlineInputBorder())),
          const SizedBox(height: 14),
          TextField(controller: _password, obscureText: true, decoration: InputDecoration(labelText: t('password'), border: const OutlineInputBorder())),
          const SizedBox(height: 14),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(t('server'), style: const TextStyle(fontSize: 14, color: Colors.black54)),
            children: [
              TextField(controller: _server, keyboardType: TextInputType.url, decoration: const InputDecoration(border: OutlineInputBorder(), helperText: 'Emulator: http://10.0.2.2:8000/api · Phone: http://<laptop-ip>:8000/api')),
            ],
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xFFA3392A)))),
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _login, child: Text(_busy ? '…' : t('login'))),
          const SizedBox(height: 12),
          const Text('Demo karigar: 9000000002 · password', textAlign: TextAlign.center, style: TextStyle(color: Colors.black45, fontSize: 13)),
          const SizedBox(height: 4),
          Text('${t('partner_j')}: 9000000001', textAlign: TextAlign.center, style: const TextStyle(color: Colors.black45, fontSize: 13)),
          const SizedBox(height: 4),
          const Icon(Icons.lock_outline, color: gold, size: 18),
        ]),
      ),
    );
  }
}
