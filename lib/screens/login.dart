// Sign in, two-step code, register + verify, forgot / reset password — same steps as the website's login page.
import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';

enum _Mode { login, twoFactor, register, verify, forgot, reset }

class LoginScreen extends StatefulWidget {
  final bool register;
  final bool verify;
  const LoginScreen({super.key, this.register = false, this.verify = false});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late _Mode mode = widget.verify ? _Mode.verify : (widget.register ? _Mode.register : _Mode.login);
  bool busy = false;
  bool hide = true;
  String? msg;
  bool msgOk = false;
  String? challenge;
  String verifyVia = 'email';
  String pendingLogin = '';

  final login = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  final name = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final pw2 = TextEditingController();

  void go(_Mode m) => setState(() {
        mode = m;
        msg = null;
        code.clear();
      });

  void say(String? text, {bool ok = false}) => setState(() {
        msg = text;
        msgOk = ok;
      });

  Future<void> run(Future<void> Function() fn) async {
    setState(() {
      busy = true;
      msg = null;
    });
    try {
      await fn();
    } catch (e) {
      say(e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> finish(Map res) async {
    await app.saveSession(toS(res['token']), Map<String, dynamic>.from(res['user'] as Map));
    if (!app.isClient) {
      say('This app is for customers. Staff please use the website workspace.');
      await Api.post('/logout').catchError((_) => null);
      await app.clearSession();
      return;
    }
    await Api.refreshCartCount();
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> doLogin() => run(() async {
        pendingLogin = login.text.trim();
        if (pendingLogin.isEmpty || password.text.isEmpty) throw ApiError('Enter your email or phone and your password.', 0);
        final res = await Api.post('/login', {'login': pendingLogin, 'password': password.text}) as Map;
        if (toB(res['two_factor'])) {
          challenge = toS(res['challenge']);
          go(_Mode.twoFactor);
          say(res['dev_code'] != null ? 'Developer machine — the code is ${res['dev_code']}' : 'We sent a code to ${toS(res['sent_to'])}.', ok: true);
          return;
        }
        await finish(res);
      });

  Future<void> doTwoFactor() => run(() async => finish(await Api.post('/login/verify', {'challenge': challenge, 'code': code.text.trim()}) as Map));

  Future<void> doRegister() => run(() async {
        if (password.text != pw2.text) throw ApiError('The two passwords are not the same.', 0);
        final res = await Api.post('/register', {
          'name': name.text.trim(), 'email': email.text.trim(), 'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
          'password': password.text, 'password_confirmation': pw2.text, 'verify_via': verifyVia, 'language': 'en',
        }) as Map;
        await app.saveSession(toS(res['token']), Map<String, dynamic>.from(res['user'] as Map));
        go(_Mode.verify);
        say(res['dev_code'] != null ? 'Account created. Developer machine — your code is ${res['dev_code']}' : 'Account created. We sent a code to your ${verifyVia == 'phone' ? 'phone' : 'email'}.', ok: true);
      });

  Future<void> doVerify() => run(() async {
        final user = await Api.post('/me/verify', {'code': code.text.trim(), 'via': verifyVia}) as Map;
        await app.updateUser(Map<String, dynamic>.from(user));
        if (mounted) Navigator.pop(context, true);
      });

  Future<void> doForgot() => run(() async {
        pendingLogin = login.text.trim();
        if (pendingLogin.isEmpty) throw ApiError('Enter your email or phone.', 0);
        final res = await Api.post('/password/forgot', {'login': pendingLogin}) as Map;
        go(_Mode.reset);
        say(res['dev_code'] != null ? 'Developer machine — the code is ${res['dev_code']}' : toS(res['message']), ok: true);
      });

  Future<void> doReset() => run(() async {
        final res = await Api.post('/password/reset', {
          'login': pendingLogin, 'code': code.text.trim(), 'password': password.text, 'password_confirmation': pw2.text,
        }) as Map;
        password.clear();
        pw2.clear();
        go(_Mode.login);
        login.text = pendingLogin;
        say(toS(res['message']), ok: true);
      });

  Widget field(TextEditingController c, String label, {bool secret = false, TextInputType? type, IconData? icon}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          obscureText: secret && hide,
          keyboardType: type,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: icon == null ? null : Icon(icon),
            suffixIcon: secret ? IconButton(icon: Icon(hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => hide = !hide)) : null,
          ),
        ),
      );

  Widget submit(String label, VoidCallback onTap) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: busy ? null : onTap,
          child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(label),
        ),
      );

  String get _passwordRules {
    final r = app.settings['password_rules'];
    if (r is! Map) return '';
    return 'At least ${toI(r['min'])} characters${toB(r['mixed']) ? ', upper and lower case' : ''}${toB(r['numbers']) ? ', a number' : ''}${toB(r['symbols']) ? ', a symbol' : ''}.';
  }

  List<Widget> get body => switch (mode) {
        _Mode.login => [
            const Text('Sign in', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            field(login, 'Email or phone', type: TextInputType.emailAddress, icon: Icons.person_outline),
            field(password, 'Password', secret: true, icon: Icons.lock_outline),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => go(_Mode.forgot), child: const Text('Forgot password?'))),
            submit('Sign in', doLogin),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text('New customer?'),
              TextButton(onPressed: () => go(_Mode.register), child: const Text('Create account')),
            ]),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () { login.text = 'client1@example.com'; password.text = 'Client@12345'; },
              child: const Text('Fill demo client account'),
            ),
          ],
        _Mode.twoFactor => [
            const Text('2-step sign-in', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            field(code, '6-digit code', type: TextInputType.number, icon: Icons.pin_outlined),
            submit('Verify', doTwoFactor),
            TextButton(onPressed: () => go(_Mode.login), child: const Text('← Back')),
          ],
        _Mode.register => [
            const Text('Create account', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            field(name, 'Full name', icon: Icons.badge_outlined),
            field(email, 'Email', type: TextInputType.emailAddress, icon: Icons.email_outlined),
            field(phone, 'Phone (optional)', type: TextInputType.phone, icon: Icons.phone_outlined),
            field(password, 'Password', secret: true, icon: Icons.lock_outline),
            field(pw2, 'Repeat password', secret: true, icon: Icons.lock_outline),
            if (_passwordRules.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_passwordRules, style: const TextStyle(fontSize: 12, color: C.inkSoft))),
            const Text('Send my verification code by:'),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              ChoiceChip(label: const Text('Email'), selected: verifyVia == 'email', onSelected: (_) => setState(() => verifyVia = 'email')),
              ChoiceChip(label: const Text('Phone'), selected: verifyVia == 'phone', onSelected: (_) => setState(() => verifyVia = 'phone')),
            ]),
            const SizedBox(height: 8),
            submit('Create account', doRegister),
            TextButton(onPressed: () => go(_Mode.login), child: const Text('I already have an account')),
          ],
        _Mode.verify => [
            const Text('Verify your account', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('You need to verify your email or phone before placing an order.', style: TextStyle(color: C.inkSoft)),
            const SizedBox(height: 16),
            field(code, 'Verification code', type: TextInputType.number, icon: Icons.pin_outlined),
            submit('Verify', doVerify),
            TextButton(
              onPressed: () => run(() async {
                final r = await Api.post('/me/verify/resend', {'via': verifyVia}) as Map;
                say(r['dev_code'] != null ? 'Developer machine — the code is ${r['dev_code']}' : 'A new code was sent.', ok: true);
              }),
              child: const Text('Send a new code'),
            ),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Skip for now')),
          ],
        _Mode.forgot => [
            const Text('Reset password', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            field(login, 'Email or phone', type: TextInputType.emailAddress, icon: Icons.person_outline),
            submit('Send code', doForgot),
            TextButton(onPressed: () => go(_Mode.login), child: const Text('← Back')),
          ],
        _Mode.reset => [
            const Text('New password', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            field(code, 'Code', type: TextInputType.number, icon: Icons.pin_outlined),
            field(password, 'New password', secret: true, icon: Icons.lock_outline),
            field(pw2, 'Repeat new password', secret: true, icon: Icons.lock_outline),
            submit('Change password', doReset),
            TextButton(onPressed: () => go(_Mode.login), child: const Text('← Back')),
          ],
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tos Decor')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Container(
          height: 120,
          margin: const EdgeInsets.only(bottom: 20),
          decoration: BoxDecoration(color: C.maroon, borderRadius: BorderRadius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            Opacity(opacity: 0.55, child: NetImage('/img/login-scene.webp')),
            const Center(child: Text('តោះ ដេគ័រ · Tos Decor', style: TextStyle(color: C.goldSoft, fontSize: 22, fontWeight: FontWeight.bold))),
          ]),
        ),
        if (msg != null)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: msgOk ? const Color(0xFFE3F3E8) : const Color(0xFFFBE4E1), borderRadius: BorderRadius.circular(12)),
            child: Text(msg!, style: TextStyle(color: msgOk ? C.ok : C.danger)),
          ),
        ...body,
      ]),
    );
  }
}
