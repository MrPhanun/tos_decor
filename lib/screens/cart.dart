// Cart — server cart (same as the website when signed in): quantities, stock warnings, totals, checkout.
import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart' show tab;
import '../widgets.dart';
import 'checkout.dart';
import 'login.dart';
import 'product.dart';

/// Totals box — the same rows as the website's totalsHtml()
class Totals extends StatelessWidget {
  final Map q;
  const Totals(this.q, {super.key});

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value, {Color? color, bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(color: color ?? C.ink, fontWeight: bold ? FontWeight.bold : null))),
            Text(value, style: TextStyle(color: color ?? C.ink, fontWeight: bold ? FontWeight.bold : null)),
          ]),
        );
    final bundles = (q['bundles'] as List? ?? []).map((b) => toS(b['name'])).join(', ');
    return Column(children: [
      row('Subtotal', app.money(q['subtotal'])),
      if (toD(q['promo_discount']) > 0) row('Promotions${bundles.isEmpty ? '' : ' ($bundles)'}', '−${app.money(q['promo_discount'])}', color: C.ok),
      if (toD(q['coupon_discount']) > 0) row('Coupon ${toS((q['coupon'] as Map?)?['code'])}', '−${app.money(q['coupon_discount'])}', color: C.ok),
      if (toD(q['points_discount']) > 0) row('Loyalty points (${toI(q['points_used'])})', '−${app.money(q['points_discount'])}', color: C.ok),
      if (toD(q['delivery_fee']) > 0) row('Delivery fee', app.money(q['delivery_fee'])),
      if (toD(q['gift_wrap_fee']) > 0) row('Gift wrap', app.money(q['gift_wrap_fee'])),
      row('Tax ${toD(q['tax_rate']).toStringAsFixed(0)}%${toB(q['tax_included']) ? ' (incl.)' : ''}', app.money(q['tax_amount']), color: C.inkSoft),
      const Divider(),
      Row(children: [
        const Expanded(child: Text('Grand total', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
        Dual(q['total'], size: 20),
      ]),
    ]);
  }
}

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  Map? q;
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  void _apply(Map data) {
    q = data;
    app.setCart((data['items'] as List).fold<int>(0, (s, i) => s + toI(i['quantity'])));
  }

  Future<void> load() async {
    if (!app.isClient) return;
    setState(() => error = null);
    try {
      final data = Map.from(await Api.get('/cart') as Map);
      setState(() => _apply(data));
    } catch (e) {
      setState(() => error = e.toString());
    }
  }

  Future<void> update(dynamic variantId, int qty) async {
    setState(() => busy = true);
    final data = await attempt(context, () => Api.put('/cart/$variantId', {'quantity': qty}));
    if (!mounted) return;
    setState(() {
      busy = false;
      if (data != null) _apply(Map.from(data as Map));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your cart')),
      body: _body(),
    );
  }

  Widget _body() {
    if (!app.signedIn) {
      return EmptyState('🛒', 'Sign in to see your cart.\nTrack your orders and save addresses.',
          action: FilledButton(
            onPressed: () async {
              final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
              if (ok == true) load();
              setState(() {});
            },
            child: const Text('Sign in'),
          ));
    }
    if (!app.isClient) return const EmptyState('🧾', 'Staff accounts use the POS on the website to sell.');
    if (error != null) {
      return EmptyState('⚠️', error!, action: FilledButton(onPressed: load, child: const Text('Retry')));
    }
    if (q == null) return const Center(child: CircularProgressIndicator());
    final items = q!['items'] as List;
    if (items.isEmpty) {
      return EmptyState('🏮', 'Your cart is empty.', action: FilledButton(onPressed: () => tab.value = 1, child: const Text('Khmer New Year Specials')));
    }
    final blocked = items.any((i) => !toB(i['available']));
    return Column(children: [
      if (busy) const LinearProgressIndicator(),
      Expanded(
        child: RefreshIndicator(
          onRefresh: load,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            for (final i in items) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductScreen(id: toI(i['product_id'])))),
                      child: SizedBox(width: 72, height: 72, child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Container(color: C.surface2, child: NetImage(i['image'])))),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(L(i, 'product_name'), style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('${toS(i['variant_name'])} · ${toS(i['sku'])}', style: const TextStyle(fontSize: 12, color: C.inkSoft)),
                        Row(children: [
                          Text(app.money(i['unit_price']), style: const TextStyle(color: C.brand, fontWeight: FontWeight.w600)),
                          if (toD(i['unit_price']) < toD(i['list_price'])) ...[
                            const SizedBox(width: 6),
                            Text(app.money(i['list_price']), style: const TextStyle(fontSize: 12, color: C.inkSoft, decoration: TextDecoration.lineThrough)),
                          ],
                        ]),
                        if (!toB(i['available'])) const Pill('No longer for sale', color: C.danger)
                        else if (toI(i['quantity']) > toI(i['stock'])) Pill('Only ${toI(i['stock'])} left', color: C.warn),
                        const SizedBox(height: 4),
                        Row(children: [
                          _qtyBtn(Icons.remove, busy ? null : () => update(i['variant_id'], toI(i['quantity']) - 1)),
                          Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('${toI(i['quantity'])}', style: const TextStyle(fontWeight: FontWeight.bold))),
                          _qtyBtn(Icons.add, busy || toI(i['quantity']) >= toI(i['stock']) ? null : () => update(i['variant_id'], toI(i['quantity']) + 1)),
                          const Spacer(),
                          Text(app.money(i['line_total']), style: const TextStyle(fontWeight: FontWeight.bold)),
                          IconButton(icon: const Icon(Icons.delete_outline, color: C.danger), onPressed: busy ? null : () => update(i['variant_id'], 0)),
                        ]),
                      ]),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Totals(q!))),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Delivery fee, coupon & loyalty points → Checkout', style: TextStyle(fontSize: 12, color: C.inkSoft)),
            ),
          ]),
        ),
      ),
      Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: blocked
                  ? null
                  : () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutScreen()));
                      load();
                    },
              child: Text(blocked ? 'Remove items that are no longer for sale' : 'Checkout →'),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _qtyBtn(IconData icon, VoidCallback? onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(border: Border.all(color: C.line), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 18, color: onTap == null ? C.line : C.brand),
        ),
      );
}
