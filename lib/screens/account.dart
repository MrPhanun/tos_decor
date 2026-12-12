// Account — the website's client menu: My orders, Wishlist, My returns, Loyalty points, My addresses,
// Chat with us, Notifications, Profile. Plus "Server" so the phone knows where the shop runs.
import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';
import 'checkout.dart' show showAddressForm;
import 'login.dart';
import 'orders.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  void push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w)).then((_) => setState(() {}));

  Future<void> signIn({bool register = false}) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => LoginScreen(register: register)));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final u = app.user;
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (!app.signedIn) ...[
          const EmptyState('🏮', 'Sign in to track your orders, save addresses and earn loyalty points.'),
          FilledButton(onPressed: () => signIn(), child: const Text('Sign in')),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => signIn(register: true), child: const Text('Create account')),
          const SizedBox(height: 20),
        ] else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                CircleAvatar(radius: 28, backgroundColor: C.goldSoft,
                    child: Text(toS(u?['name']).isEmpty ? '?' : toS(u?['name'])[0].toUpperCase(), style: const TextStyle(fontSize: 24, color: C.brand, fontWeight: FontWeight.bold))),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(toS(u?['name']), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Text(toS(u?['email']).isNotEmpty ? toS(u?['email']) : toS(u?['phone']), style: const TextStyle(color: C.inkSoft)),
                  const SizedBox(height: 4),
                  app.verified ? const Pill('Verified', color: C.ok) : GestureDetector(
                    onTap: () => push(const LoginScreen(verify: true)),
                    child: const Pill('Not verified — tap to verify', color: C.warn),
                  ),
                ])),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Card(child: Column(children: [
            _item(Icons.receipt_long_outlined, 'My orders', () => push(const MyOrdersScreen())),
            _item(Icons.favorite_border, 'Wishlist', () => push(const WishlistScreen())),
            _item(Icons.undo, 'My returns', () => push(const ReturnsScreen())),
            _item(Icons.workspace_premium_outlined, 'Loyalty points', () => push(const LoyaltyScreen())),
            _item(Icons.place_outlined, 'My addresses', () => push(const AddressesScreen())),
            _item(Icons.chat_bubble_outline, 'Chat with us', () => push(const ChatScreen())),
            _item(Icons.notifications_none, 'Notifications', () => push(const NotificationsScreen())),
            _item(Icons.person_outline, 'Profile', () => push(const ProfileScreen()), last: true),
          ])),
          const SizedBox(height: 12),
        ],
        Card(child: Column(children: [
          _item(Icons.dns_outlined, 'Server: ${app.server}', serverDialog),
          if (toS(app.settings['shop_phone']).isNotEmpty) _item(Icons.phone_outlined, 'Shop: ${toS(app.settings['shop_phone'])}', null),
          if (app.signedIn)
            _item(Icons.logout, 'Sign out', () async {
              await Api.post('/logout').catchError((_) => null);
              await app.clearSession();
              setState(() {});
            }, color: C.danger, last: true),
        ])),
      ]),
    );
  }

  Widget _item(IconData icon, String label, VoidCallback? onTap, {Color color = C.ink, bool last = false}) => Column(children: [
        ListTile(
          leading: Icon(icon, color: color == C.ink ? C.brand : color),
          title: Text(label, style: TextStyle(color: color), overflow: TextOverflow.ellipsis),
          trailing: onTap == null ? null : const Icon(Icons.chevron_right, color: C.inkSoft),
          onTap: onTap,
        ),
        if (!last) const Divider(height: 1, indent: 56),
      ]);

  Future<void> serverDialog() async {
    final c = TextEditingController(text: app.server);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Shop server'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('The address of your Tos Decor website.\n'
              '• Chrome on this PC: http://localhost:3100\n'
              '• iPhone on the same Wi-Fi: http://YOUR-PC-IP:3100\n'
              '• Online: https://your-domain', style: TextStyle(fontSize: 13, color: C.inkSoft)),
          const SizedBox(height: 12),
          TextField(controller: c, keyboardType: TextInputType.url, autocorrect: false, decoration: const InputDecoration(labelText: 'Server address')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save & test')),
        ],
      ),
    );
    if (ok != true) return;
    await app.setServer(c.text);
    try {
      await Api.loadSettings();
      if (mounted) toast(context, 'Connected to ${toS(app.settings['shop_name'])} ✓');
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
    setState(() {});
  }
}

/* ---------------- wishlist ---------------- */
class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Wishlist')),
        body: Loader<Map>(
          load: () async => Map.from(await Api.get('/wishlist') as Map),
          builder: (context, w, reload) {
            final items = w['items'] as List;
            if (items.isEmpty) return const EmptyState('🤍', 'Your wishlist is empty.');
            return RefreshIndicator(onRefresh: reload, child: ListView(padding: const EdgeInsets.only(top: 16, bottom: 24), children: [ProductGrid(items)]));
          },
        ),
      );
}

/* ---------------- returns ---------------- */
class ReturnsScreen extends StatelessWidget {
  const ReturnsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My returns')),
        body: Loader<Map>(
          load: () async => Map.from(await Api.get('/my/returns') as Map),
          builder: (context, res, reload) {
            final list = res['data'] as List;
            if (list.isEmpty) return const EmptyState('↩️', 'No returns.');
            return ListView(padding: const EdgeInsets.all(16), children: [
              for (final r in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(child: ListTile(
                    title: Text('${toS(r['return_no'])} · ${toS(r['order_no'])}'),
                    subtitle: Text([
                      toS(r['kind']) == 'cancel' ? 'Cancellation' : '${toS(r['product_name'])} ${toS(r['variant_name'])} × ${toI(r['quantity'])}',
                      toS(r['reason']),
                      if (toS(r['staff_note']).isNotEmpty) 'Shop: ${toS(r['staff_note'])}',
                    ].join('\n')),
                    trailing: statusPill(r['status']),
                  )),
                ),
            ]);
          },
        ),
      );
}

/* ---------------- loyalty ---------------- */
class LoyaltyScreen extends StatelessWidget {
  const LoyaltyScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Loyalty points')),
        body: Loader<List>(
          load: () async => [await Api.get('/my/loyalty'), await Api.get('/loyalty?per_page=50')],
          builder: (context, data, _) {
            final l = data[0] as Map;
            final history = (data[1] as Map)['data'] as List? ?? [];
            return ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [C.maroon, C.brand]), borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Your points', style: TextStyle(color: Colors.white70)),
                  Text('${toI(l['balance'])}', style: const TextStyle(color: C.gold, fontSize: 40, fontWeight: FontWeight.bold)),
                  Text('Worth ${app.money(l['value'])}', style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 8),
                  Text('Earn ${toD(l['points_per_dollar']).toStringAsFixed(0)} point(s) per \$1 · 1 point = ${app.money(l['point_value'])} · redeem from ${toI(l['min_redeem'])} points',
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ),
              const SectionTitle('History'),
              if (history.isEmpty) const Text('No points yet.', style: TextStyle(color: C.inkSoft)),
              for (final h in history)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(toS(h['order_no']).isEmpty ? toS(h['type']) : '${toS(h['type'])} · ${toS(h['order_no'])}'),
                  subtitle: Text(toS(h['created_at'])),
                  trailing: Text('${toI(h['points']) > 0 ? '+' : ''}${toI(h['points'])}',
                      style: TextStyle(fontWeight: FontWeight.bold, color: toI(h['points']) >= 0 ? C.ok : C.danger)),
                ),
            ]);
          },
        ),
      );
}

/* ---------------- addresses ---------------- */
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  int version = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My addresses')),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: C.brand,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add),
          label: const Text('Add address'),
          onPressed: () async {
            if (await showAddressForm(context) != null) setState(() => version++);
          },
        ),
        body: Loader<Map>(
          key: ValueKey(version),
          load: () async => Map.from(await Api.get('/addresses?per_page=20') as Map),
          builder: (context, res, _) {
            final list = res['data'] as List;
            if (list.isEmpty) return const EmptyState('📍', 'No addresses yet.');
            return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
              for (final a in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(child: ListTile(
                    title: Row(children: [
                      Flexible(child: Text('${toS(a['label'])} · ${toS(a['recipient'])}', overflow: TextOverflow.ellipsis)),
                      if (toB(a['is_default'])) const Padding(padding: EdgeInsets.only(left: 6), child: Pill('Default', color: C.ok)),
                    ]),
                    subtitle: Text('${toS(a['phone'])}\n${toS(a['address_line'])}, ${L(a, 'province_name')}'),
                    isThreeLine: true,
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'edit') {
                          if (await showAddressForm(context, address: a as Map) != null) setState(() => version++);
                        } else {
                          await attempt(context, () => Api.delete('/addresses/${toI(a['id'])}'));
                          setState(() => version++);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: C.danger))),
                      ],
                    ),
                  )),
                ),
            ]);
          },
        ),
      );
}

/* ---------------- notifications ---------------- */
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Notifications'), actions: [
          TextButton(
            onPressed: () async {
              await attempt(context, () => Api.post('/notifications/read-all'));
              if (context.mounted) toast(context, 'All marked as read');
            },
            child: const Text('Mark all read', style: TextStyle(color: C.goldSoft)),
          ),
        ]),
        body: Loader<Map>(
          load: () async => Map.from(await Api.get('/notifications') as Map),
          builder: (context, res, reload) {
            final list = res['data'] as List;
            if (list.isEmpty) return const EmptyState('🔔', 'No notifications.');
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final n = list[i] as Map;
                  final unread = n['read_at'] == null;
                  return ListTile(
                    tileColor: unread ? C.goldSoft : null,
                    leading: Icon(unread ? Icons.notifications_active : Icons.notifications_none, color: C.brand),
                    title: Text(toS(n['title']), style: TextStyle(fontWeight: unread ? FontWeight.bold : null)),
                    subtitle: Text('${toS(n['body'])}\n${toS(n['created_at'])}'),
                    isThreeLine: true,
                    onTap: () async {
                      if (unread) await Api.post('/notifications/${toI(n['id'])}/read').catchError((_) => null);
                      final m = RegExp(r'open=(\d+)').firstMatch(toS(n['link']));
                      if (m != null && toS(n['link']).contains('my-orders') && context.mounted) {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderScreen(id: int.parse(m.group(1)!))));
                      }
                      reload();
                    },
                  );
                },
              ),
            );
          },
        ),
      );
}

/* ---------------- chat ---------------- */
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final msgs = <dynamic>[];
  final input = TextEditingController();
  final scroll = ScrollController();
  Timer? poll;
  bool sending = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
    poll = Timer.periodic(const Duration(seconds: 8), (_) => load(quiet: true));
  }

  @override
  void dispose() {
    poll?.cancel();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load({bool quiet = false}) async {
    try {
      final after = msgs.isEmpty ? '' : '?after=${toI(msgs.last['id'])}';
      final res = await Api.get('/chat/messages$after') as Map;
      final list = res['messages'] as List;
      if (!mounted) return;
      if (list.isNotEmpty || msgs.isEmpty) {
        setState(() {
          msgs.addAll(list);
          error = null;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
        });
      }
    } catch (e) {
      if (!quiet && mounted) setState(() => error = e.toString());
    }
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    setState(() => sending = true);
    final r = await attempt(context, () => Api.post('/chat/messages', {'body': text}));
    if (!mounted) return;
    setState(() => sending = false);
    if (r != null) {
      input.clear();
      await load(quiet: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = toI(app.user?['id']);
    return Scaffold(
      appBar: AppBar(title: const Text('Chat with us')),
      body: Column(children: [
        if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!, style: const TextStyle(color: C.danger))),
        Expanded(
          child: msgs.isEmpty
              ? const EmptyState('💬', 'Ask us anything about products, delivery or your order.')
              : ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.all(12),
                  itemCount: msgs.length,
                  itemBuilder: (_, i) {
                    final m = msgs[i] as Map;
                    final mine = toI(m['sender_id']) == me;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: mine ? C.brand : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: mine ? null : Border.all(color: C.line),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (!mine) Text(toS(m['sender_name']), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: C.gold)),
                          Text(toS(m['body']), style: TextStyle(color: mine ? Colors.white : C.ink)),
                          Text(toS(m['created_at']), style: TextStyle(fontSize: 10, color: mine ? Colors.white60 : C.inkSoft)),
                        ]),
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(child: TextField(controller: input, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Type a message…', isDense: true))),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: C.brand),
                onPressed: sending ? null : send,
                icon: const Icon(Icons.send),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/* ---------------- profile ---------------- */
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final name = TextEditingController(text: toS(app.user?['name']));
  late final phone = TextEditingController(text: toS(app.user?['phone']));
  final current = TextEditingController();
  final pw = TextEditingController();
  final pw2 = TextEditingController();
  bool busy = false;

  Future<void> saveProfile() async {
    final u = app.user ?? {};
    setState(() => busy = true);
    final res = await attempt(context, () => Api.put('/me', {
          'name': name.text.trim(), 'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
          'language': toS(u['language']).isEmpty ? 'en' : u['language'], 'avatar': u['avatar'], 'telegram_chat_id': u['telegram_chat_id'],
          'notify_email': toB(u['notify_email']), 'notify_telegram': toB(u['notify_telegram']), 'two_factor_enabled': toB(u['two_factor_enabled']),
        }));
    if (!mounted) return;
    setState(() => busy = false);
    if (res is Map) {
      await app.updateUser(Map<String, dynamic>.from(res));
      if (mounted) toast(context, 'Saved');
    }
  }

  Future<void> changePassword() async {
    setState(() => busy = true);
    final res = await attempt(context, () => Api.put('/me/password', {'current_password': current.text, 'password': pw.text, 'password_confirmation': pw2.text}));
    if (!mounted) return;
    setState(() => busy = false);
    if (res != null) {
      current.clear();
      pw.clear();
      pw2.clear();
      toast(context, 'Password changed.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Your details', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 10),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
            const SizedBox(height: 10),
            Text('Email: ${toS(app.user?['email'])}', style: const TextStyle(color: C.inkSoft)),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : saveProfile, child: const Text('Save'))),
          ]))),
          const SizedBox(height: 12),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Change password', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: current, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
            const SizedBox(height: 10),
            TextField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'New password')),
            const SizedBox(height: 10),
            TextField(controller: pw2, obscureText: true, decoration: const InputDecoration(labelText: 'Repeat new password')),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: OutlinedButton(onPressed: busy ? null : changePassword, child: const Text('Change password'))),
          ]))),
        ]),
      );
}
