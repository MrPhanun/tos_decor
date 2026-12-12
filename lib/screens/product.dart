// Product page — gallery, size / colour variants, price with promotions, stock, quantity,
// add to cart, wishlist, reviews and "You may also like" (same as the website).
import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart' show tab;
import '../widgets.dart';
import 'login.dart';

class ProductScreen extends StatelessWidget {
  final int id;
  const ProductScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Product')),
      body: Loader<Map>(
        load: () async {
          final d = Map.from(await Api.get('/public/products/$id') as Map);
          Set<int> wish = {};
          if (app.isClient) {
            try {
              wish = ((await Api.get('/wishlist') as Map)['ids'] as List).map(toI).toSet();
            } catch (_) {}
          }
          d['wished'] = wish.contains(id);
          return d;
        },
        builder: (context, d, reload) => _ProductBody(d),
      ),
    );
  }
}

class _ProductBody extends StatefulWidget {
  final Map d;
  const _ProductBody(this.d);

  @override
  State<_ProductBody> createState() => _ProductBodyState();
}

class _ProductBodyState extends State<_ProductBody> {
  late final Map p = widget.d['product'] as Map;
  late final List variants = widget.d['variants'] as List;
  late final List<String> images = (p['images'] as List).map(toS).toList();
  late bool wished = toB(widget.d['wished']);
  String? size;
  String? color;
  int qty = 1;
  int photo = 0;
  bool busy = false;
  Timer? tick;

  List<String> get sizes => variants.map((v) => toS(v['size'])).where((s) => s.isNotEmpty).toSet().toList();
  List<String> get colors => variants.map((v) => toS(v['color'])).where((s) => s.isNotEmpty).toSet().toList();

  Map? get current {
    if (variants.isEmpty) return null;
    String? n(dynamic v) => toS(v).isEmpty ? null : toS(v);
    return (variants.firstWhere((v) => n(v['size']) == size && n(v['color']) == color, orElse: () => null) ??
        variants.firstWhere((v) => n(v['size']) == size, orElse: () => null) ??
        variants.first) as Map;
  }

  @override
  void initState() {
    super.initState();
    if (variants.isNotEmpty) {
      size = toS(variants.first['size']).isEmpty ? null : toS(variants.first['size']);
      color = toS(variants.first['color']).isEmpty ? null : toS(variants.first['color']);
    }
    // flash sale countdown
    if (variants.any((v) => v['flash_ends'] != null)) tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  Future<bool> _needClient() async {
    if (app.isClient) return true;
    if (app.signedIn) {
      toast(context, 'Staff accounts use the POS to sell.', error: true);
      return false;
    }
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
    return ok == true && app.isClient;
  }

  Future<void> addToCart() async {
    final v = current;
    if (v == null || !await _needClient()) return;
    setState(() => busy = true);
    final r = await attempt(context, () => Api.post('/cart', {'variant_id': toI(v['id']), 'quantity': qty}));
    if (mounted) setState(() => busy = false);
    if (r == null || !mounted) return;
    app.setCart(toI(r['count']));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: C.maroon,
      content: Text(toB(r['limited']) ? 'Only ${toI(r['quantity'])} available — your cart has the maximum.' : 'Added to cart'),
      action: SnackBarAction(label: 'View cart', textColor: C.gold, onPressed: () {
        Navigator.of(context).popUntil((r) => r.isFirst);
        tab.value = 2;
      }),
    ));
  }

  Future<void> toggleWish() async {
    if (!await _needClient()) return;
    if (!mounted) return;
    final r = await attempt(context, () => Api.post('/wishlist/${toI(p['id'])}'));
    if (r == null || !mounted) return;
    setState(() => wished = toB(r['saved']));
    toast(context, wished ? 'Saved for later' : 'Removed from wishlist');
  }

  String _countdown(dynamic ends) {
    final e = DateTime.tryParse(toS(ends).replaceFirst(' ', 'T'));
    if (e == null) return '';
    var s = e.difference(DateTime.now());
    if (s.isNegative) s = Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${s.inDays}d ${two(s.inHours % 24)}:${two(s.inMinutes % 60)}:${two(s.inSeconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final v = current;
    final price = toD(v?['price']);
    final list = toD(v?['list_price']);
    final stock = toI(v?['stock']);
    final reviews = widget.d['reviews'] as List? ?? [];
    final related = widget.d['related'] as List? ?? [];
    final pics = images.isEmpty ? [''] : images;

    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          // gallery
          AspectRatio(
            aspectRatio: 1.15,
            child: Stack(children: [
              PageView.builder(
                itemCount: pics.length,
                onPageChanged: (n) => setState(() => photo = n),
                itemBuilder: (_, n) => Container(color: C.surface2, child: NetImage(pics[n], fit: BoxFit.contain)),
              ),
              if (pics.length > 1)
                Positioned(bottom: 10, left: 0, right: 0, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var n = 0; n < pics.length; n++)
                    Container(margin: const EdgeInsets.all(3), width: 8, height: 8,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: n == photo ? C.brand : C.line)),
                ])),
              Positioned(
                right: 10,
                top: 10,
                child: CircleAvatar(
                  backgroundColor: Colors.white,
                  child: IconButton(icon: Icon(wished ? Icons.favorite : Icons.favorite_border, color: C.danger), onPressed: toggleWish),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, children: [
                if (toB(p['is_kny_special'])) const Pill('✦ New Year Specials', color: C.gold),
                if (toS(p['brand_name']).isNotEmpty) Pill(toS(p['brand_name'])),
                if (toS(p['category_name']).isNotEmpty) Pill(L(p, 'category_name'), color: C.brand),
              ]),
              const SizedBox(height: 8),
              Text(L(p, 'name'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: C.ink)),
              if (toS(p['name_km']).isNotEmpty) Text(toS(p['name_km']), style: const TextStyle(fontSize: 18, color: C.inkSoft)),
              if (widget.d['rating'] != null)
                Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [
                  stars(widget.d['rating'], size: 18),
                  Text('  ${widget.d['rating']} · ${reviews.length} reviews', style: const TextStyle(color: C.inkSoft)),
                ])),
              const SizedBox(height: 12),
              // price
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(app.money(price), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: C.brand)),
                if (price < list) ...[
                  const SizedBox(width: 8),
                  Text(app.money(list), style: const TextStyle(fontSize: 16, color: C.inkSoft, decoration: TextDecoration.lineThrough)),
                  const SizedBox(width: 8),
                  Pill(v?['flash_ends'] != null ? 'Flash sale' : toS(v?['promo']), color: C.danger),
                ],
              ]),
              Text(app.riel(price), style: const TextStyle(color: C.inkSoft)),
              if (v?['flash_ends'] != null)
                Padding(padding: const EdgeInsets.only(top: 6), child: Pill('⚡ Ends in ${_countdown(v?['flash_ends'])}', color: C.danger)),
              // variants
              if (sizes.length > 1 || (sizes.length == 1 && colors.length > 1)) ...[
                const SizedBox(height: 16),
                const Text('Size', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final s in sizes)
                    ChoiceChip(label: Text(s), selected: toS(v?['size']) == s, onSelected: (_) => setState(() {
                      size = s;
                      if (!variants.any((x) => toS(x['size']) == s && toS(x['color']) == (color ?? ''))) {
                        final first = variants.firstWhere((x) => toS(x['size']) == s, orElse: () => null);
                        color = first == null || toS(first['color']).isEmpty ? null : toS(first['color']);
                      }
                    })),
                ]),
              ],
              if (colors.length > 1) ...[
                const SizedBox(height: 16),
                const Text('Color', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in colors)
                    ChoiceChip(
                      label: Text(c),
                      selected: toS(v?['color']) == c,
                      onSelected: variants.any((x) => toS(x['color']) == c && (size == null || toS(x['size']) == size))
                          ? (_) => setState(() => color = c)
                          : null,
                    ),
                ]),
              ],
              const SizedBox(height: 16),
              // stock
              Row(children: [
                statusPill(v?['stock_status']),
                if (toS(v?['stock_status']) == 'low_stock') Text('  Only $stock left', style: const TextStyle(color: C.warn)),
                const Spacer(),
                Text('SKU ${toS(v?['sku'])}', style: const TextStyle(fontSize: 12, color: C.inkSoft)),
              ]),
              if (toS(p['description']).isNotEmpty) ...[
                const SizedBox(height: 16),
                Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(toS(p['description']), style: const TextStyle(height: 1.5)),
                  if (toS(p['unit_name']).isNotEmpty)
                    Padding(padding: const EdgeInsets.only(top: 6), child: Text('Sold per ${toS(p['unit_name']).toLowerCase()}', style: const TextStyle(color: C.inkSoft))),
                ]))),
              ],
              const SizedBox(height: 12),
              Text('🚚 Delivery: Phnom Penh 1 day · provinces 1–5 days   🎁 Gift wrap ${app.money(app.settings['gift_wrap_fee'])}',
                  style: const TextStyle(fontSize: 12, color: C.inkSoft)),
            ]),
          ),
          // reviews
          const SectionTitle('Reviews'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (reviews.isEmpty) const Text('No reviews yet.', style: TextStyle(color: C.inkSoft)),
              for (final r in reviews) ...[
                Row(children: [stars(r['rating']), const SizedBox(width: 8), Text(toS(r['name']), style: const TextStyle(fontWeight: FontWeight.w600))]),
                if (toS(r['comment']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(toS(r['comment']))),
                if (toS(r['photo']).isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 6), child: SizedBox(height: 90, width: 90, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: NetImage(r['photo'])))),
                const Divider(height: 20),
              ],
              const Text('Only customers who received this product can review it — from “My orders”.', style: TextStyle(fontSize: 12, color: C.inkSoft)),
            ]))),
          ),
          if (related.isNotEmpty) ...[const SectionTitle('You may also like'), ProductGrid(related)],
        ]),
      ),
      // bottom bar: quantity + add to cart
      Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: C.line))),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: SafeArea(
          top: false,
          child: Row(children: [
            Container(
              decoration: BoxDecoration(border: Border.all(color: C.line), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.remove), onPressed: qty > 1 ? () => setState(() => qty--) : null),
                Text('$qty', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                IconButton(icon: const Icon(Icons.add), onPressed: qty < (stock < 1 ? 1 : stock) ? () => setState(() => qty++) : null),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: busy || stock < 1 ? null : addToCart,
                icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.add_shopping_cart),
                label: Text(stock < 1 ? 'Out of stock' : 'Add to cart'),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}
