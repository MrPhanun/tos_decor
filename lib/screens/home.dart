// Home — same sections as the website: banners, announcements, flash sale, New Year Specials,
// categories, best sellers, new arrivals.
import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';
import 'shop.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, {bool special = false, int? categoryId, String sort = '', String title = 'Shop'}) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => ShopScreen(special: special, categoryId: categoryId, sort: sort, title: title, pushed: true),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(toS(app.settings['shop_name']).isEmpty ? 'Tos Decor' : toS(app.settings['shop_name']),
            style: const TextStyle(fontWeight: FontWeight.bold, color: C.goldSoft)),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () => showSearch(context: context, delegate: ProductSearch())),
        ],
      ),
      body: Loader<Map>(
        load: () async {
          if (app.settings.isEmpty) await Api.loadSettings();
          return Map.from(await Api.get('/public/home') as Map);
        },
        builder: (context, h, reload) {
          final s = app.settings;
          final cats = (s['categories'] as List? ?? []).where((c) => c['parent_id'] == null).toList();
          final best = h['best_sellers'] as List? ?? [];
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              _Hero(banners: h['banners'] as List? ?? [], onShop: () => _open(context, special: true, title: 'Khmer New Year Specials')),
              for (final a in (h['announcements'] as List? ?? []))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.gold.withValues(alpha: 0.4))),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: L(a, 'title'), style: const TextStyle(fontWeight: FontWeight.bold)),
                      TextSpan(text: ' — ${L(a, 'body')}'),
                    ])),
                  ),
                ),
              if (h['flash'] != null) _FlashBox(h['flash'] as Map),
              SectionTitle('✦ Khmer New Year Specials', onMore: () => _open(context, special: true, title: 'Khmer New Year Specials')),
              ProductGrid(h['specials'] as List? ?? []),
              const SectionTitle('Shop by category'),
              SizedBox(
                height: 76,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: cats.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final c = cats[i] as Map;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _open(context, categoryId: toI(c['id']), title: L(c, 'name')),
                      child: Container(
                        width: 130,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(L(c, 'name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, color: C.brand)),
                          if (toS(c['name_km']).isNotEmpty) Text(toS(c['name_km']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.inkSoft)),
                        ]),
                      ),
                    );
                  },
                ),
              ),
              if (best.isNotEmpty) ...[
                SectionTitle('Best sellers', onMore: () => _open(context, sort: 'popular', title: 'Best sellers')),
                ProductGrid(best),
              ],
              SectionTitle('New arrivals', onMore: () => _open(context, title: 'All products')),
              ProductGrid(h['new_arrivals'] as List? ?? []),
            ]),
          );
        },
      ),
    );
  }
}

/// Banner carousel with the Sangkran pictures (Administration → Design & theme on the website)
class _Hero extends StatefulWidget {
  final List banners;
  final VoidCallback onShop;
  const _Hero({required this.banners, required this.onShop});

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  final ctrl = PageController();
  Timer? timer;
  int page = 0;

  List get banners => widget.banners.isNotEmpty
      ? widget.banners
      : [{'title': toS(app.settings['shop_name']).isEmpty ? 'Tos Decor' : app.settings['shop_name'], 'body': 'Khmer New Year decorations'}];

  List<String> get scenes {
    final d = app.settings['design'];
    final list = d is Map ? (d['banner_images'] as List? ?? []).map((e) => toS(e)).where((e) => e.isNotEmpty).toList() : <String>[];
    return list.isNotEmpty ? list : ['/img/sangkran-scene.webp', '/img/sangkran-angkunh.webp'];
  }

  @override
  void initState() {
    super.initState();
    if (banners.length > 1) {
      timer = Timer.periodic(const Duration(seconds: 6), (_) {
        if (!ctrl.hasClients) return;
        ctrl.animateToPage((page + 1) % banners.length, duration: const Duration(milliseconds: 500), curve: Curves.easeInOut);
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final season = app.settings['season'];
    final greeting = season is Map && toB(season['active']) ? toS(season['greeting_km']) : '';
    return SizedBox(
      height: 210,
      child: Stack(children: [
        PageView.builder(
          controller: ctrl,
          itemCount: banners.length,
          onPageChanged: (n) => setState(() => page = n),
          itemBuilder: (_, n) {
            final b = banners[n] as Map;
            return Stack(fit: StackFit.expand, children: [
              Container(color: C.maroon, child: NetImage(scenes[n % scenes.length])),
              Container(decoration: BoxDecoration(gradient: LinearGradient(
                colors: [C.maroon.withValues(alpha: 0.92), C.maroon.withValues(alpha: 0.35)],
                begin: Alignment.centerLeft, end: Alignment.centerRight))),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (greeting.isNotEmpty && n == 0) Text(greeting, style: const TextStyle(color: C.gold, fontSize: 16, fontWeight: FontWeight.bold)),
                  Text(L(b, 'title'), maxLines: 2, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(L(b, 'body'), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: C.maroon),
                    onPressed: widget.onShop,
                    child: const Text('Shop →', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ]),
              ),
            ]);
          },
        ),
        if (banners.length > 1)
          Positioned(
            bottom: 10,
            left: 0,
            right: 0,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var n = 0; n < banners.length; n++)
                AnimatedContainer(duration: const Duration(milliseconds: 250), margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: n == page ? 18 : 7, height: 7,
                    decoration: BoxDecoration(color: n == page ? C.gold : Colors.white54, borderRadius: BorderRadius.circular(4))),
            ]),
          ),
      ]),
    );
  }
}

class _FlashBox extends StatefulWidget {
  final Map flash;
  const _FlashBox(this.flash);

  @override
  State<_FlashBox> createState() => _FlashBoxState();
}

class _FlashBoxState extends State<_FlashBox> {
  Timer? t;

  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.flash;
    final ends = DateTime.tryParse(toS(f['ends_at']).replaceFirst(' ', 'T'));
    final left = ends == null ? Duration.zero : ends.difference(DateTime.now());
    final s = left.isNegative ? Duration.zero : left;
    String two(int n) => n.toString().padLeft(2, '0');
    final off = toS(f['discount_type']) == 'percent' ? '${toD(f['value']).toStringAsFixed(0)}%' : app.money(f['value']);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.danger)),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('⚡ ${toS(f['name'])}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('$off off', style: const TextStyle(color: C.inkSoft)),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: C.danger, borderRadius: BorderRadius.circular(8)),
            child: Text('Ends in ${s.inDays}d ${two(s.inHours % 24)}:${two(s.inMinutes % 60)}:${two(s.inSeconds % 60)}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ]),
      ),
    );
  }
}
