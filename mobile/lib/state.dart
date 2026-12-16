import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';
import 'offline.dart';

/// App-wide state: session, language and a change counter screens listen to.
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  // Android emulator reaches the computer's localhost at 10.0.2.2.
  static const defaultServer = 'http://10.0.2.2:8000/api';

  late SharedPreferences _prefs;
  late ApiClient api;
  Me? me;
  String lang = 'mr';
  bool langChosen = false;
  int version = 0;
  bool offline = false;
  int pendingCount = 0; // entries waiting for this user's approval (badge on the Entries tab)

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    lang = _prefs.getString('lang') ?? 'mr';
    langChosen = _prefs.getBool('lang_chosen') ?? false;
    api = ApiClient(baseUrl: _prefs.getString('server') ?? defaultServer, token: _prefs.getString('token'));
    api.onUnauthorized = () => logout();
    await LocalDb.instance.open();
    final cached = _prefs.getString('me');
    if (api.token != null && cached != null) {
      me = LocalDb.decodeMe(cached);
      // refresh in background; stay logged in when offline
      api.get('/me').then((r) {
        me = Me.fromJson(Map<String, dynamic>.from(r['user'] as Map));
        _prefs.setString('me', LocalDb.encodeMe(r['user']));
        notifyListeners();
      }).catchError((_) {});
    }
  }

  String get server => api.baseUrl;

  Future<void> login(String server, String phone, String password) async {
    api.baseUrl = server.trim();
    api.token = null;
    final r = await api.post('/auth/login', {'phone': phone, 'password': password, 'device_name': 'mobile'});
    api.token = r['token'] as String;
    me = Me.fromJson(Map<String, dynamic>.from(r['user'] as Map));
    await _prefs.setString('server', api.baseUrl);
    await _prefs.setString('token', api.token!);
    await _prefs.setString('me', LocalDb.encodeMe(r['user']));
    // The phone's choice wins (it may be Hinglish, which the server stores as Hindi).
    if (me!.language != serverLang) api.patch('/me', {'language': serverLang}).catchError((_) => <String, dynamic>{});
    notifyListeners();
  }

  Future<void> logout() async {
    final token = api.token;
    api.token = null;
    me = null;
    await _prefs.remove('token');
    await _prefs.remove('me');
    await LocalDb.instance.clearCache();
    notifyListeners();
    if (token != null) {
      ApiClient(baseUrl: api.baseUrl, token: token).post('/auth/logout').catchError((_) => <String, dynamic>{});
    }
  }

  /// Language code the server understands (en / hi / mr). Hinglish notifications come in Hindi.
  String get serverLang => lang == 'hn' ? 'hi' : lang;

  Future<void> setLang(String value) async {
    lang = value;
    langChosen = true;
    await _prefs.setString('lang', value);
    await _prefs.setBool('lang_chosen', true);
    if (me != null) api.patch('/me', {'language': serverLang}).catchError((_) => <String, dynamic>{});
    notifyListeners();
  }

  void setOffline(bool value) {
    if (offline != value) {
      offline = value;
      notifyListeners();
    }
  }

  void setPending(int n) {
    if (pendingCount != n) {
      pendingCount = n;
      notifyListeners();
    }
  }

  /// Something in the ledger changed; screens reload.
  void changed() {
    version++;
    notifyListeners();
  }
}
