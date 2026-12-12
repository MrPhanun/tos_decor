// Shared look: colours from the website's "Sangkran" theme (maroon + gold), product cards, pictures, badges.
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'api.dart';
import 'screens/product.dart';

class C {
  static const maroon = Color(0xFF3B150F);
  static const brand = Color(0xFF5C1D13);
  static const brandSoft = Color(0xFFF5E3DB);
  static const gold = Color(0xFFC98F2E);
  static const goldSoft = Color(0xFFF8EBD4);
  static const bg = Color(0xFFFBF5EF);
  static const surface2 = Color(0xFFF6EBE3);
  static const line = Color(0xFFEAD8CB);
  static const ink = Color(0xFF2B120D);
  static const inkSoft = Color(0xFF6F5249);
  static const ok = Color(0xFF2E7D4F);
  static const warn = Color(0xFFB7791F);
  static const danger = Color(0xFFC0352B);
  static const info = Color(0xFF2C62A8);
}

ThemeData tosTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: C.brand, primary: C.brand, secondary: C.gold, surface: Colors.white);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    appBarTheme: const AppBarTheme(backgroundColor: C.maroon, foregroundColor: Colors.white, centerTitle: false),
    cardTheme: const CardThemeData(color: Colors.white, elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)), side: BorderSide(color: C.line))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: C.brand, minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(foregroundColor: C.brand, minimumSize: const Size(48, 44),
        side: const BorderSide(color: C.line), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
    inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line))),
    chipTheme: const ChipThemeData(selectedColor: C.goldSoft, side: BorderSide(color: C.line)),
  );
}

/// Shop picture: product icons are SVG, photos are JPG/PNG/WebP.
class NetImage extends StatelessWidget {
  final dynamic path;
  final BoxFit fit;
  const NetImage(this.path, {super.key, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final url = app.img(path);
    const fallback = Center(child: Icon(Icons.image_outlined, color: C.line, size: 40));
    if (url.isEmpty) return fallback;
    // In Chrome: let the browser draw the picture itself (an <img> tag), so no CORS is needed — works for SVG too.
    if (kIsWeb) {
      final svg = url.toLowerCase().split('?').first.endsWith('.svg');
      return Padding(
        padding: EdgeInsets.all(svg ? 8 : 0),
        child: Image.network(url, fit: svg ? BoxFit.contain : fit, webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
            errorBuilder: (_, __, ___) => fallback),
      );
    }
    if (url.toLowerCase().split('?').first.endsWith('.svg')) {
      return Padding(padding: const EdgeInsets.all(8), child: SvgPicture.network(url, fit: BoxFit.contain, placeholderBuilder: (_) => fallback));
    }
    return Image.network(url, fit: fit, errorBuilder: (_, __, ___) => fallback);
  }
}

/// Khmer name when the phone/app is in Khmer later; English for now (same as the website's L()).
String L(Map p, String key) => toS(p[key]);

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, {super.key, this.color = C.inkSoft});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      );
}

const _statusColor = {
  'pending': C.warn, 'accepted': C.info, 'packed': C.info, 'shipped': C.gold, 'delivered': C.ok, 'completed': C.ok,
  'cancelled': C.danger, 'returned': C.gold, 'unpaid': C.danger, 'paid': C.ok, 'partial': C.warn, 'refunded': C.gold,
  'in_stock': C.ok, 'low_stock': C.warn, 'out_of_stock': C.danger, 'requested': C.warn, 'received': C.info,
  'refund_requested': C.warn, 'rejected': C.danger, 'approved': C.ok,
};
const _statusLabel = {'pending': 'Placed', 'in_stock': 'In stock', 'low_stock': 'Low stock', 'out_of_stock': 'Out of stock', 'cod': 'Cash on delivery'};

Widget statusPill(dynamic value) {
  final v = toS(value);
  if (v.isEmpty) return const SizedBox.shrink();
  final label = _statusLabel[v] ?? (v.replaceAll('_', ' ')[0].toUpperCase() + v.replaceAll('_', ' ').substring(1));
  return Pill(label, color: _statusColor[v] ?? C.inkSoft);
}

Widget stars(dynamic rating, {double size = 14}) {
  final n = toD(rating).round();
  return Row(mainAxisSize: MainAxisSize.min, children: [
    for (var i = 0; i < 5; i++) Icon(i < n ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: C.gold),
  ]);
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? C.danger : C.maroon, duration: const Duration(seconds: 2)));
}

/// Runs an API call and shows the error message if it fails.
Future<T?> attempt<T>(BuildContext context, Future<T> Function() fn) async {
  try {
    return await fn();
  } catch (e) {
    if (context.mounted) toast(context, e.toString(), error: true);
    return null;
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final VoidCallback? onMore;
  const SectionTitle(this.title, {super.key, this.onMore});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 8, 10),
        child: Row(children: [
          Container(width: 4, height: 20, decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: C.ink))),
          if (onMore != null) TextButton(onPressed: onMore, child: const Text('See all →')),
        ]),
      );
}

/// Product card — same information as the website's .pcard
class ProductCard extends StatelessWidget {
  final Map p;
  const ProductCard(this.p, {super.key});

  @override
  Widget build(BuildContext context) {
    final price = toD(p['price']);
    final list = toD(p['list_price']);
    final promo = price < list;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductScreen(id: toI(p['id'])))),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Stack(children: [
              Positioned.fill(child: Container(color: C.surface2, child: NetImage(p['image']))),
              Positioned(
                left: 6,
                top: 6,
                child: Wrap(spacing: 4, runSpacing: 4, children: [
                  if (toB(p['is_kny_special'])) const Pill('✦ New Year', color: C.gold),
                  if (promo) Pill('${p['flash_ends'] != null ? 'Flash' : 'Sale'} −${((1 - price / list) * 100).round()}%', color: C.danger),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(L(p, 'name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (toS(p['name_km']).isNotEmpty)
                Text(toS(p['name_km']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.inkSoft)),
              const SizedBox(height: 4),
              Row(children: [
                Text(app.money(price), style: const TextStyle(color: C.brand, fontWeight: FontWeight.bold)),
                if (promo) ...[
                  const SizedBox(width: 6),
                  Text(app.money(list), style: const TextStyle(fontSize: 12, color: C.inkSoft, decoration: TextDecoration.lineThrough)),
                ],
              ]),
              if (toS(p['stock_status']) != 'in_stock') Padding(padding: const EdgeInsets.only(top: 4), child: statusPill(p['stock_status']))
              else if (p['rating'] != null) Row(children: [stars(p['rating'], size: 12), Text(' (${toI(p['review_count'])})', style: const TextStyle(fontSize: 11, color: C.inkSoft))]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Grid that sits inside a scrolling page
class ProductGrid extends StatelessWidget {
  final List items;
  const ProductGrid(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No results.', style: TextStyle(color: C.inkSoft))));
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.66),
      itemBuilder: (_, i) => ProductCard(items[i] as Map),
    );
  }
}

/// Loads data with a spinner, an error message and a Retry button.
class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function() reload) builder;
  const Loader({super.key, required this.load, required this.builder});

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  late Future<T> f = widget.load();

  Future<void> reload() async {
    final nf = widget.load();
    setState(() => f = nf);
    try {
      await nf;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: f,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.cloud_off, size: 48, color: C.inkSoft),
                  const SizedBox(height: 12),
                  Text(s.error.toString(), textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: reload, child: const Text('Retry')),
                ]),
              ),
            );
          }
          return widget.builder(context, s.data as T, reload);
        },
      );
}

class EmptyState extends StatelessWidget {
  final String emoji;
  final String text;
  final Widget? action;
  const EmptyState(this.emoji, this.text, {super.key, this.action});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(emoji, style: const TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}

/// Money with riel underneath: "$12.50 / ៛51,300"
class Dual extends StatelessWidget {
  final dynamic usd;
  final double size;
  const Dual(this.usd, {super.key, this.size = 16});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        Text(app.money(usd), style: TextStyle(fontSize: size, fontWeight: FontWeight.bold, color: C.brand)),
        Text(app.riel(usd), style: const TextStyle(fontSize: 12, color: C.inkSoft)),
      ]);
}
