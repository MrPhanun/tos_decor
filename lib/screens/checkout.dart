// Checkout — 1. delivery address  2. payment method  3. gift options  4. note, plus coupon and loyalty points.
// Totals come from the server (/cart?address_id=…&coupon=…&points=…&gift_wrap=1), exactly like the website.
import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';
import 'cart.dart';
import 'login.dart';
import 'orders.dart';

const paymentHint = {'khqr': 'Scan with any Bakong bank app', 'aba': 'ABA mobile / card', 'wing': 'Wing app', 'cod': 'Pay the courier in cash'};

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  List addresses = [];
  Map? q;
  String? error;
  bool placing = false;

  int? addressId;
  String? payment;
  String coupon = '';
  String? couponError;
  int points = 0;
  bool giftWrap = false;
  String card = 'none';
  final message = TextEditingController();
  final note = TextEditingController();
  final couponC = TextEditingController();

  List get methods => (app.settings['payment_methods'] as List? ?? []).where((m) => toB(m['is_online']) || m['code'] == 'cod').toList();

  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      if (app.settings.isEmpty) await Api.loadSettings();
      final me = await Api.get('/me');
      if (me is Map) await app.updateUser(Map<String, dynamic>.from(me));
      await loadAddresses();
      payment = methods.isEmpty ? null : toS(methods.first['code']);
      await quote();
    } catch (e) {
      setState(() => error = e.toString());
    }
  }

  Future<void> loadAddresses() async {
    final res = await Api.get('/addresses?per_page=20') as Map;
    addresses = res['data'] as List;
    if (addressId == null || !addresses.any((a) => toI(a['id']) == addressId)) {
      final def = addresses.firstWhere((a) => toB(a['is_default']), orElse: () => addresses.isEmpty ? null : addresses.first);
      addressId = def == null ? null : toI(def['id']);
    }
  }

  Future<void> quote() async {
    final p = <String, String>{};
    if (addressId != null) p['address_id'] = '$addressId';
    if (coupon.isNotEmpty) p['coupon'] = coupon;
    if (points > 0) p['points'] = '$points';
    if (giftWrap) p['gift_wrap'] = '1';
    final data = Map.from(await Api.get('/cart?${Uri(queryParameters: p).query}') as Map);
    if (!mounted) return;
    setState(() {
      q = data;
      couponError = coupon.isNotEmpty && data['coupon_error'] != null ? toS(data['coupon_error']) : null;
      if (couponError != null) coupon = '';           // a rejected code is not sent with the order
    });
    if ((data['items'] as List).isEmpty && mounted) Navigator.pop(context);
  }

  Future<void> requote() async => attempt(context, quote);

  Future<void> place() async {
    setState(() => placing = true);
    final res = await attempt(context, () => Api.post('/checkout', {
          'address_id': addressId, 'payment_method': payment, 'coupon': coupon.isEmpty ? null : coupon, 'points': points > 0 ? points : null,
          'gift_wrap': giftWrap, 'greeting_card': giftWrap ? card : 'none',
          'greeting_message': giftWrap && card != 'none' ? message.text : null, 'note': note.text.trim().isEmpty ? null : note.text.trim(),
        }));
    if (!mounted) return;
    setState(() => placing = false);
    if (res == null) return;
    app.setCart(0);
    final order = res['order'] as Map;
    final pay = res['payment'] as Map;
    toast(context, 'Thank you for your order!');
    Navigator.pushReplacement(context, MaterialPageRoute(
      builder: (_) => OrderScreen(id: toI(order['id']), openPayment: toS(pay['type']) != 'cod'),
    ));
  }

  Widget card_(String title, List<Widget> children, {Widget? action}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))), if (action != null) action]),
          const SizedBox(height: 8),
          ...children,
        ]))),
      );

  @override
  Widget build(BuildContext context) {
    final s = app.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: error != null
          ? EmptyState('⚠️', error!, action: FilledButton(onPressed: () { setState(() => error = null); start(); }, child: const Text('Retry')))
          : q == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(16), children: [
                  if (!app.verified)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        const Expanded(child: Text('Please verify your email or phone to place orders.')),
                        TextButton(
                          onPressed: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen(verify: true)));
                            setState(() {});
                          },
                          child: const Text('Verify →'),
                        ),
                      ]),
                    ),
                  card_('1. Delivery address', [
                    if (addresses.isEmpty) const Text('Add a delivery address ↑', style: TextStyle(color: C.inkSoft)),
                    for (final a in addresses)
                      _Choice(
                        selected: toI(a['id']) == addressId,
                        onTap: () { setState(() => addressId = toI(a['id'])); requote(); },
                        title: '${toS(a['label'])} · ${toS(a['recipient'])} · ${toS(a['phone'])}',
                        subtitle: '${toS(a['address_line'])}, ${L(a, 'province_name')}',
                      ),
                  ], action: TextButton(
                    onPressed: () async {
                      final saved = await showAddressForm(context);
                      if (saved != null) {
                        addressId = toI(saved['id']);
                        await attempt(context, loadAddresses);
                        await requote();
                      }
                    },
                    child: const Text('+ Add address'),
                  )),
                  card_('2. Payment method', [
                    for (final m in methods)
                      _Choice(
                        selected: toS(m['code']) == payment,
                        onTap: () => setState(() => payment = toS(m['code'])),
                        title: L(m, 'name'),
                        subtitle: paymentHint[toS(m['code'])] ?? '',
                      ),
                  ]),
                  card_('3. Gift options', [
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: giftWrap,
                      onChanged: (v) { setState(() => giftWrap = v ?? false); requote(); },
                      title: Text('Gift wrap (+${app.money(s['gift_wrap_fee'])})'),
                    ),
                    if (giftWrap) ...[
                      Wrap(spacing: 8, children: [
                        for (final c in const [['none', 'No card'], ['km', 'Khmer card · កាតខ្មែរ'], ['en', 'English card']])
                          ChoiceChip(label: Text(c[1]), selected: card == c[0], onSelected: (_) => setState(() => card = c[0])),
                      ]),
                      if (card != 'none')
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: TextField(controller: message, maxLength: 300, maxLines: 2,
                              decoration: const InputDecoration(labelText: 'Your message', hintText: 'សូមជូនពរឆ្នាំថ្មី សុខសប្បាយ… / Wishing you a happy New Year…')),
                        ),
                    ],
                  ]),
                  card_('4. Note', [
                    TextField(controller: note, maxLength: 255, decoration: const InputDecoration(hintText: 'Delivery instructions (optional)')),
                  ]),
                  card_('Total', [
                    Row(children: [
                      Expanded(child: TextField(controller: couponC, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(hintText: 'Coupon code', isDense: true))),
                      const SizedBox(width: 8),
                      OutlinedButton(onPressed: () { coupon = couponC.text.trim().toUpperCase(); requote(); }, child: const Text('Apply')),
                    ]),
                    if (couponError != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(couponError!, style: const TextStyle(color: C.danger))),
                    const SizedBox(height: 8),
                    if (toI(q!['points_balance']) >= toI(s['min_redeem_points']) && toI(q!['points_balance']) > 0)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: points > 0,
                        onChanged: (v) { setState(() => points = v == true ? toI(q!['points_balance']) : 0); requote(); },
                        title: Text('Use points: ${toI(q!['points_balance'])} (worth ${app.money(toI(q!['points_balance']) * toD(s['point_value']))})'),
                        subtitle: q!['points_error'] == null ? null : Text(toS(q!['points_error']), style: const TextStyle(color: C.danger)),
                      )
                    else
                      Text('Loyalty points: ${toI(q!['points_balance'])} (redeem from ${toI(s['min_redeem_points'])})', style: const TextStyle(fontSize: 12, color: C.inkSoft)),
                    const Divider(),
                    for (final i in q!['items'] as List)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(children: [
                          Expanded(child: Text('${L(i, 'product_name')}  ${toS(i['variant_name'])} × ${toI(i['quantity'])}', style: const TextStyle(fontSize: 13))),
                          Text(app.money(i['line_total']), style: const TextStyle(fontSize: 13)),
                        ]),
                      ),
                    const Divider(),
                    Totals(q!),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('You will earn ${toI(q!['points_to_earn'])} points.', style: const TextStyle(fontSize: 12, color: C.inkSoft)),
                    ),
                  ]),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: placing || addressId == null || payment == null || !app.verified || (q!['items'] as List).any((i) => !toB(i['available'])) ? null : place,
                      child: placing ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Place order'),
                    ),
                  ),
                  const SizedBox(height: 24),
                ]),
    );
  }
}

class _Choice extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final String title;
  final String subtitle;
  const _Choice({required this.selected, required this.onTap, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: selected ? C.goldSoft : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? C.gold : C.line, width: selected ? 2 : 1),
            ),
            child: Row(children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? C.brand : C.inkSoft),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (subtitle.isNotEmpty) Text(subtitle, style: const TextStyle(fontSize: 12, color: C.inkSoft)),
              ])),
            ]),
          ),
        ),
      );
}

/// Add / edit a delivery address (same fields as the website: label, recipient, phone, province, address, default)
Future<Map?> showAddressForm(BuildContext context, {Map? address}) async {
  final provinces = await attempt(context, () => Api.get('/public/provinces'));
  if (provinces == null || !context.mounted) return null;
  final label = TextEditingController(text: toS(address?['label']).isEmpty ? 'Home' : toS(address?['label']));
  final recipient = TextEditingController(text: toS(address?['recipient']).isEmpty ? toS(app.user?['name']) : toS(address?['recipient']));
  final phone = TextEditingController(text: toS(address?['phone']).isEmpty ? toS(app.user?['phone']) : toS(address?['phone']));
  final line = TextEditingController(text: toS(address?['address_line']));
  int? province = address == null ? null : toI(address['province_id']);
  bool isDefault = address == null ? true : toB(address['is_default']);
  bool saving = false;
  String? err;

  return showModalBottomSheet<Map>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(address == null ? 'Add address' : 'Edit address', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: label, decoration: const InputDecoration(labelText: 'Label (Home, Work…)')),
            const SizedBox(height: 10),
            TextField(controller: recipient, decoration: const InputDecoration(labelText: 'Recipient')),
            const SizedBox(height: 10),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: province,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Province'),
              items: [
                for (final p in provinces as List)
                  DropdownMenuItem(value: toI(p['id']), child: Text('${L(p, 'name')} — ${app.money(p['fee'])}', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => set(() => province = v),
            ),
            const SizedBox(height: 10),
            TextField(controller: line, maxLines: 2, decoration: const InputDecoration(labelText: 'Address (house, street, village, commune)')),
            CheckboxListTile(contentPadding: EdgeInsets.zero, value: isDefault, onChanged: (v) => set(() => isDefault = v ?? false), title: const Text('Default address')),
            if (err != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(err!, style: const TextStyle(color: C.danger))),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        set(() { saving = true; err = null; });
                        try {
                          final body = {'label': label.text.trim(), 'recipient': recipient.text.trim(), 'phone': phone.text.trim(),
                              'province_id': province, 'address_line': line.text.trim(), 'is_default': isDefault};
                          final saved = address == null ? await Api.post('/addresses', body) : await Api.put('/addresses/${toI(address['id'])}', body);
                          if (ctx.mounted) Navigator.pop(ctx, saved is Map ? saved : <String, dynamic>{});
                        } catch (e) {
                          set(() { saving = false; err = e.toString(); });
                        }
                      },
                child: const Text('Save'),
              ),
            ),
          ]),
        ),
      ),
    ),
  );
}
