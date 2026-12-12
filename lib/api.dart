// The single place that talks to the Tos Decor Laravel API (/api/*), the same API the website uses.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ---------- small helpers: MySQL decimals often arrive as strings ----------
double toD(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int toI(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
bool toB(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';
String toS(dynamic v) => v == null ? '' : '$v';

class ApiError implements Exception {
  final String message;
  final int status;
  ApiError(this.message, this.status);
  @override
  String toString() => message;
}

/// Signed-in user, token, server address, shop settings and the cart badge.
class App extends ChangeNotifier {
  App._();
  static final App i = App._();

  // On a computer (Chrome) localhost works. On the iPhone use your PC's Wi-Fi IP, e.g. http://192.168.1.20:3100
  static const defaultServer = 'http://localhost:3100';

  String server = defaultServer;
  String? token;
  Map<String, dynamic>? user;
  Map<String, dynamic> settings = {};
  int cartCount = 0;

  bool get signedIn => token != null;
  bool get isClient => user?['role'] == 'client';
  bool get verified => toB(user?['verified']);
  double get rate => toD(settings['exchange_rate']) == 0 ? 4100 : toD(settings['exchange_rate']);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    server = p.getString('server') ?? defaultServer;
    token = p.getString('token');
    final u = p.getString('user');
    user = u == null ? null : jsonDecode(u) as Map<String, dynamic>;
  }

  Future<void> setServer(String s) async {
    server = s.trim().replaceAll(RegExp(r'/+$'), '');
    if (!server.startsWith('http')) server = 'http://$server';
    (await SharedPreferences.getInstance()).setString('server', server);
    notifyListeners();
  }

  Future<void> saveSession(String tok, Map<String, dynamic> u) async {
    token = tok;
    user = u;
    final p = await SharedPreferences.getInstance();
    await p.setString('token', tok);
    await p.setString('user', jsonEncode(u));
    notifyListeners();
  }

  Future<void> updateUser(Map<String, dynamic> u) async {
    user = u;
    (await SharedPreferences.getInstance()).setString('user', jsonEncode(u));
    notifyListeners();
  }

  Future<void> clearSession() async {
    token = null;
    user = null;
    cartCount = 0;
    final p = await SharedPreferences.getInstance();
    await p.remove('token');
    await p.remove('user');
    notifyListeners();
  }

  void setCart(int n) {
    cartCount = n;
    notifyListeners();
  }

  /// '/img/products/x.svg' or '/uploads/a.jpg' -> full URL on the shop server
  String img(dynamic path) {
    final s = toS(path);
    if (s.isEmpty) return '';
    if (s.startsWith('http')) return s;
    return server + (s.startsWith('/') ? s : '/$s');
  }

  // ---------- money: USD stored, riel shown with the shop's exchange rate (rounded to 100) ----------
  String money(dynamic usd) {
    final n = toD(usd);
    return '${n < 0 ? '−' : ''}\$${_fmt(n.abs().toStringAsFixed(2))}';
  }

  String riel(dynamic usd) {
    final r = ((toD(usd) * rate) / 100).round() * 100;
    return '៛${_fmt(r.toString())}';
  }

  static String _fmt(String s) {
    final parts = s.split('.');
    final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return parts.length > 1 ? '$whole.${parts[1]}' : whole;
  }
}

final app = App.i;

class Api {
  static Map<String, String> _headers(bool json) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        if (app.token != null) 'Authorization': 'Bearer ${app.token}',
      };

  static Future<dynamic> get(String path) => _send('GET', path);
  static Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body ?? {});
  static Future<dynamic> put(String path, [Object? body]) => _send('PUT', path, body ?? {});
  static Future<dynamic> delete(String path) => _send('DELETE', path);

  static Future<dynamic> _send(String method, String path, [Object? body]) async {
    final uri = Uri.parse('${app.server}/api$path');
    http.Response res;
    try {
      final req = http.Request(method, uri)..headers.addAll(_headers(body != null));
      if (body != null) req.body = jsonEncode(body);
      res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 20)));
    } catch (_) {
      throw ApiError('Cannot reach the shop at ${app.server}. Check the server address in Account → Server, and that the website is running.', 0);
    }
    if (res.statusCode == 401 && app.signedIn && !path.startsWith('/login')) {
      await app.clearSession();
      throw ApiError('Your session has ended. Please sign in again.', 401);
    }
    if (res.statusCode == 204) return null;
    dynamic data;
    try {
      data = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiError('The server did not answer properly (HTTP ${res.statusCode}).', res.statusCode);
    }
    if (res.statusCode >= 400) {
      String msg = 'Request failed';
      if (data is Map) {
        final errors = data['errors'];
        final first = errors is Map && errors.isNotEmpty ? (errors.values.first as List).first : null;
        final m = toS(data['message']);
        msg = (m.isNotEmpty && !RegExp(r'\(and \d+ more').hasMatch(m)) ? m : toS(first ?? m);
      }
      throw ApiError(msg, res.statusCode);
    }
    return data;
  }

  /// shop settings + payment methods + categories (cached in app.settings)
  static Future<void> loadSettings() async {
    app.settings = Map<String, dynamic>.from(await get('/public/settings') as Map);
  }

  static Future<void> refreshCartCount() async {
    if (!app.isClient) return;
    try {
      final q = await get('/cart') as Map;
      app.setCart((q['items'] as List).fold<int>(0, (s, i) => s + toI(i['quantity'])));
    } catch (_) {}
  }
}
