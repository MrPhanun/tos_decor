// Browse / search / Khmer New Year Specials — same filters as the website: category, price, sort, pages of 12.
import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';
import 'product.dart';

class ShopScreen extends StatefulWidget {
  final bool special;
  final int? categoryId;
  final String sort;
  final String q;
  final String title;
  final bool pushed;
  const ShopScreen({super.key, this.special = false, this.categoryId, this.sort = '', this.q = '', this.title = 'Shop', this.pushed = false});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  late bool special = widget.special;
  late int? categoryId = widget.categoryId;
  late String sort = widget.sort;
  late String q = widget.q;
  String min = '';
  String max = '';

  final items = <dynamic>[];
  int page = 1;
  int lastPage = 1;
  int total = 0;
  bool loading = false;
  String? error;
  final scroll = ScrollController();

  static const sorts = {'': 'Newest', 'price_asc': 'Price: low to high', 'price_desc': 'Price: high to low', 'popular': 'Most popular', 'rating': 'Top rated'};

  @override
  void initState() {
    super.initState();
    load(reset: true);
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 400 && !loading && page < lastPage) {
        page++;
        load();
      }
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> load({bool reset = false}) async {
    if (reset) {
      page = 1;
      items.clear();
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (app.settings.isEmpty) await Api.loadSettings();
      final p = <String, String>{'page': '$page', 'per_page': '12'};
      if (q.isNotEmpty) p['q'] = q;
      if (categoryId != null) p['category_id'] = '$categoryId';
      if (sort.isNotEmpty) p['sort'] = sort;
      if (min.isNotEmpty) p['min'] = min;
      if (max.isNotEmpty) p['max'] = max;
      if (special) p['special'] = '1';
      final res = await Api.get('/public/products?${Uri(queryParameters: p).query}') as Map;
      setState(() {
        items.addAll(res['data'] as List);
        lastPage = toI(res['last_page']);
        total = toI(res['total']);
      });
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void priceSheet() {
    final minC = TextEditingController(text: min);
    final maxC = TextEditingController(text: max);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Price (USD)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: minC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min \$'))),
            const SizedBox(width: 12),
            Expanded(child: TextField(controller: maxC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max \$'))),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () { min = max = ''; Navigator.pop(ctx); load(reset: true); }, child: const Text('Clear'))),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(onPressed: () { min = minC.text.trim(); max = maxC.text.trim(); Navigator.pop(ctx); load(reset: true); }, child: const Text('Apply'))),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cats = (app.settings['categories'] as List? ?? []).where((c) => c['parent_id'] == null).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(q.isNotEmpty ? '“$q”' : (special ? 'New Year Specials' : widget.title)),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => showSearch<String?>(context: context, delegate: ProductSearch()),
          ),
        ],
      ),
      body: Column(children: [
        // categories
        SizedBox(
          height: 52,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(label: const Text('✦ Specials'), selected: special, onSelected: (v) { special = v; load(reset: true); }),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: const Text('All'), selected: categoryId == null, onSelected: (_) { categoryId = null; load(reset: true); }),
              ),
              for (final c in cats)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(L(c, 'name')),
                    selected: categoryId == toI(c['id']),
                    onSelected: (_) { categoryId = toI(c['id']); load(reset: true); },
                  ),
                ),
            ],
          ),
        ),
        // count, price, sort
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
          child: Row(children: [
            Text('$total products', style: const TextStyle(color: C.inkSoft)),
            if (q.isNotEmpty) TextButton(onPressed: () { q = ''; load(reset: true); }, child: const Text('Clear search')),
            const Spacer(),
            IconButton(
              tooltip: 'Price',
              icon: Icon(Icons.tune, color: min.isNotEmpty || max.isNotEmpty ? C.gold : C.inkSoft),
              onPressed: priceSheet,
            ),
            DropdownButton<String>(
              value: sort,
              underline: const SizedBox.shrink(),
              items: [for (final e in sorts.entries) DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(fontSize: 14)))],
              onChanged: (v) { sort = v ?? ''; load(reset: true); },
            ),
          ]),
        ),
        Expanded(
          child: error != null && items.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => load(reset: true), child: const Text('Retry')),
                ])))
              : items.isEmpty && loading
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty
                      ? const EmptyState('🏮', 'No results.')
                      : RefreshIndicator(
                          onRefresh: () => load(reset: true),
                          child: GridView.builder(
                            controller: scroll,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: items.length + (page < lastPage ? 1 : 0),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.66),
                            itemBuilder: (_, i) => i >= items.length
                                ? const Center(child: CircularProgressIndicator())
                                : ProductCard(items[i] as Map),
                          ),
                        ),
        ),
      ]),
    );
  }
}

/// Search with suggestions from /public/suggest (same as the website's search box)
class ProductSearch extends SearchDelegate<String?> {
  ProductSearch() : super(searchFieldLabel: 'Search lanterns, flags, garlands…');

  @override
  List<Widget> buildActions(BuildContext context) => [if (query.isNotEmpty) IconButton(icon: const Icon(Icons.clear), onPressed: () => query = '')];

  @override
  Widget buildLeading(BuildContext context) => IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => close(context, null));

  @override
  Widget buildResults(BuildContext context) {
    final term = query.trim();
    if (term.isEmpty) return const SizedBox.shrink();
    // open the results as a shop page
    final nav = Navigator.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      close(context, null);
      nav.push(MaterialPageRoute(builder: (_) => ShopScreen(q: term, pushed: true)));
    });
    return const Center(child: CircularProgressIndicator());
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    final term = query.trim();
    if (term.length < 2) return const Padding(padding: EdgeInsets.all(20), child: Text('Type at least 2 letters…', style: TextStyle(color: C.inkSoft)));
    return FutureBuilder(
      future: Api.get('/public/suggest?${Uri(queryParameters: {'q': term}).query}'),
      builder: (context, s) {
        if (!s.hasData) return const LinearProgressIndicator();
        final list = s.data as List;
        if (list.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Text('No suggestions — press search.'));
        return ListView(children: [
          for (final r in list)
            ListTile(
              leading: r['type'] == 'product'
                  ? SizedBox(width: 44, height: 44, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Container(color: C.surface2, child: NetImage(r['image']))))
                  : const Icon(Icons.category_outlined, color: C.gold),
              title: Text(toS(r['label'])),
              subtitle: toS(r['label_km']).isEmpty ? null : Text(toS(r['label_km'])),
              onTap: () {
                final nav = Navigator.of(context);
                close(context, null);
                if (r['type'] == 'product') {
                  nav.push(MaterialPageRoute(builder: (_) => ProductScreen(id: toI(r['id']))));
                } else {
                  nav.push(MaterialPageRoute(builder: (_) => ShopScreen(categoryId: toI(r['id']), title: toS(r['label']), pushed: true)));
                }
              },
            ),
        ]);
      },
    );
  }
}
