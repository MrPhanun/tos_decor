// My orders + order page: tracking timeline, courier, payment (KHQR / ABA / Wing reference + "I have paid"),
// cancel, reorder, reviews and returns — same as the website.
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../api.dart';
import '../main.dart' show tab;
import '../widgets.dart';
import 'cart.dart';

String _date(dynamic v) {
  final d = DateTime.tryParse(toS(v).replaceFirst(' ', 'T'));
  if (d == null) return '—';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]} ${d.year}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  static const tabs = [['', 'All'], ['pending', 'Placed'], ['accepted', 'Accepted'], ['shipped', 'Shipped'], ['delivered', 'Delivered'], ['cancelled', 'Cancelled']];
  String status = '';
  int page = 1;

  Future<Map> load() async => Map.from(await Api.get('/my/orders?page=$page${status.isEmpty ? '' : '&status=$status'}') as Map);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My orders')),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 4), scrollDirection: Axis.horizontal, children: [
            for (final t in tabs)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text(t[1]), selected: status == t[0], onSelected: (_) => setState(() { status = t[0]; page = 1; })),
              ),
          ]),
        ),
        Expanded(
          child: Loader<Map>(
            key: ValueKey('$status-$page'),
            load: load,
            builder: (context, res, reload) {
              final list = res['data'] as List;
              if (list.isEmpty) return EmptyState('📦', 'Nothing here yet.', action: FilledButton(onPressed: () { Navigator.pop(context); tab.value = 1; }, child: const Text('Start shopping')));
              return RefreshIndicator(
                onRefresh: reload,
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  for (final o in list) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderScreen(id: toI(o['id']))));
                        reload();
                      },
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(children: [
                            SizedBox(width: 56, height: 56, child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Container(color: C.surface2, child: NetImage(o['image'])))),
                            const SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(toS(o['order_no']), style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Wrap(spacing: 4, runSpacing: 4, children: [
                                statusPill(o['status']),
                                if (toS(o['payment_status']) != 'paid' && !['cancelled', 'returned'].contains(toS(o['status']))) statusPill(o['payment_status']),
                              ]),
                              const SizedBox(height: 4),
                              Text('${_date(o['created_at'])} · ${toI(o['item_count'])} item(s) · ${toS(o['channel']) == 'pos' ? 'in store' : toS(o['payment_method']).toUpperCase()}',
                                  style: const TextStyle(fontSize: 12, color: C.inkSoft)),
                            ])),
                            Dual(o['total'], size: 15),
                          ]),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (toI(res['last_page']) > 1)
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      OutlinedButton(onPressed: page > 1 ? () => setState(() => page--) : null, child: const Text('Previous')),
                      Text('Page $page of ${toI(res['last_page'])}'),
                      OutlinedButton(onPressed: page < toI(res['last_page']) ? () => setState(() => page++) : null, child: const Text('Next')),
                    ]),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class OrderScreen extends StatefulWidget {
  final int id;
  final bool openPayment;
  const OrderScreen({super.key, required this.id, this.openPayment = false});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  late bool autoPay = widget.openPayment;
  int version = 0;

  static const stepLabel = {'placed': 'Placed', 'accepted': 'Accepted', 'packed': 'Packed', 'shipped': 'Shipped', 'delivered': 'Delivered', 'cancelled': 'Cancelled'};

  void reload() => setState(() => version++);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Order')),
      body: Loader<Map>(
        key: ValueKey(version),
        load: () async => Map.from(await Api.get('/my/orders/${widget.id}') as Map),
        builder: (context, d, _) {
          final o = d['order'] as Map;
          final timeline = d['timeline'] as List? ?? [];
          final items = d['items'] as List? ?? [];
          final payments = d['payments'] as List? ?? [];
          final returns = d['returns'] as List? ?? [];
          final reviewed = (d['reviewed'] as List? ?? []).map(toI).toSet();
          final payInfo = d['payment_info'] as Map?;
          final delivery = d['delivery'] as Map?;
          final status = toS(o['status']);
          final delivered = ['delivered', 'completed'].contains(status);
          final paidPending = payments.any((p) => toS(p['status']) == 'pending' && toS(p['reference']).isNotEmpty);
          final needsPay = payInfo != null && toS(payInfo['type']) != 'cod' && toS(o['payment_status']) != 'paid';

          final steps = status == 'cancelled'
              ? timeline
              : ['placed', 'accepted', 'packed', 'shipped', 'delivered']
                  .map((s) => timeline.firstWhere((x) => x['status'] == s, orElse: () => {'status': s, 'at': null}))
                  .toList();

          if (autoPay && needsPay && !paidPending) {
            autoPay = false;
            WidgetsBinding.instance.addPostFrameCallback((_) => showPayment(context, o, payInfo, reload));
          }

          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(child: Text('Order ${toS(o['order_no'])}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
              statusPill(status),
              const SizedBox(width: 4),
              statusPill(o['payment_status']),
            ]),
            const SizedBox(height: 12),
            if (needsPay)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: paidPending ? const Color(0xFFE3EDF9) : C.goldSoft, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(child: Text(paidPending
                      ? 'We received your payment confirmation — the shop is checking it.'
                      : 'Waiting for your ${toS(o['payment_method']).toUpperCase()} payment of ${app.money(o['total'])}.')),
                  if (!paidPending) FilledButton(onPressed: () => showPayment(context, o, payInfo, reload), child: const Text('Pay now')),
                ]),
              ),
            // tracking
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Track order', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              for (var n = 0; n < steps.length; n++)
                _Step(
                  label: stepLabel[toS(steps[n]['status'])] ?? toS(steps[n]['status']),
                  at: steps[n]['at'] == null ? '—' : _date(steps[n]['at']),
                  done: steps[n]['at'] != null,
                  cancel: toS(steps[n]['status']) == 'cancelled',
                  last: n == steps.length - 1,
                ),
              if (delivery != null)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(10)),
                  child: Row(children: [
                    const Icon(Icons.local_shipping_outlined, color: C.brand),
                    const SizedBox(width: 8),
                    Expanded(child: Text([
                      toS(delivery['courier_name']).isEmpty ? 'Courier' : toS(delivery['courier_name']),
                      if (toS(delivery['tracking_no']).isNotEmpty) 'Tracking ${toS(delivery['tracking_no'])}',
                      if (toS(delivery['courier_phone']).isNotEmpty) '☎ ${toS(delivery['courier_phone'])}',
                    ].join(' · '))),
                    statusPill(delivery['status']),
                  ]),
                ),
              if (toS(o['cancel_reason']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Reason: ${toS(o['cancel_reason'])}', style: const TextStyle(color: C.inkSoft))),
            ]))),
            const SizedBox(height: 12),
            // items
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Items', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              for (final i in items)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 52, height: 52, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Container(color: C.surface2, child: NetImage(i['image'])))),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(toS(i['product_name']), style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('${toS(i['variant_name'])} · ${app.money(i['unit_price'])} × ${toI(i['quantity'])}${toI(i['returned_qty']) > 0 ? ' · ${toI(i['returned_qty'])} returned' : ''}',
                          style: const TextStyle(fontSize: 12, color: C.inkSoft)),
                      if (delivered && i['product_id'] != null)
                        Wrap(spacing: 6, children: [
                          if (reviewed.contains(toI(i['product_id'])))
                            const Pill('Reviewed', color: C.ok)
                          else
                            TextButton(onPressed: () => reviewForm(context, toI(i['product_id']), toS(i['product_name']), reload), child: const Text('★ Write a review')),
                          if (toI(i['quantity']) > toI(i['returned_qty']))
                            TextButton(onPressed: () => returnForm(context, widget.id, toI(i['id']), toI(i['quantity']) - toI(i['returned_qty']), toS(i['product_name']), reload),
                                child: const Text('Request return')),
                        ]),
                    ])),
                    Text(app.money(i['line_total']), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ]),
                ),
            ]))),
            if (returns.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Returns', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                for (final r in returns)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${toS(r['return_no'])} · ${toS(r['kind'])} · ${toS(r['reason'])}'),
                    subtitle: toS(r['staff_note']).isEmpty ? null : Text(toS(r['staff_note'])),
                    trailing: statusPill(r['status']),
                  ),
              ]))),
            ],
            const SizedBox(height: 12),
            // totals (same rows as the website)
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Totals({
                ...o,
                'coupon': {'code': o['coupon_code']},
                'tax_rate': o['tax_rate'] ?? app.settings['tax_rate'],
              }),
              if (toI(o['points_earned']) > 0) Text('+${toI(o['points_earned'])} points earned', style: const TextStyle(fontSize: 12, color: C.inkSoft)),
            ]))),
            const SizedBox(height: 12),
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _kv('Date', _date(o['created_at'])),
              if (toS(o['shipping_address']).isNotEmpty) _kv('Delivery', '${toS(o['customer_name'])}, ${toS(o['customer_phone'])}\n${toS(o['shipping_address'])}'),
              _kv('Payment method', toS(o['payment_method']).toUpperCase()),
              if (toB(o['gift_wrap']))
                _kv('Gift wrap', toS(o['greeting_card']) != 'none' ? '${toS(o['greeting_card']) == 'km' ? 'Khmer' : 'English'} card: “${toS(o['greeting_message'])}”' : 'Yes'),
            ]))),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Reorder'),
              onPressed: () async {
                final r = await attempt(context, () => Api.post('/my/orders/${widget.id}/reorder'));
                if (r == null || !context.mounted) return;
                app.setCart(toI(r['count']));
                toast(context, '${toI(r['added'])} item(s) added to your cart');
                Navigator.of(context).popUntil((r) => r.isFirst);
                tab.value = 2;
              },
            ),
            if (['pending', 'accepted', 'packed'].contains(status)) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: C.danger),
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Cancel order'),
                onPressed: () async {
                  final why = await askText(context, 'Cancel order ${toS(o['order_no'])}', 'Ordered by mistake, changed my mind…', 'Cancel order');
                  if (why == null || !context.mounted) return;
                  final r = await attempt(context, () => Api.post('/my/orders/${widget.id}/cancel', {'reason': why}));
                  if (r == null || !context.mounted) return;
                  toast(context, toS(r['message']));
                  reload();
                },
              ),
            ],
            const SizedBox(height: 24),
          ]);
        },
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 120, child: Text(k, style: const TextStyle(color: C.inkSoft))),
          Expanded(child: Text(v)),
        ]),
      );
}

class _Step extends StatelessWidget {
  final String label;
  final String at;
  final bool done;
  final bool cancel;
  final bool last;
  const _Step({required this.label, required this.at, required this.done, required this.cancel, required this.last});

  @override
  Widget build(BuildContext context) {
    final color = cancel ? C.danger : (done ? C.ok : C.line);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          CircleAvatar(radius: 12, backgroundColor: color, child: done ? Icon(cancel ? Icons.close : Icons.check, size: 14, color: Colors.white) : null),
          if (!last) Expanded(child: Container(width: 2, color: done ? C.ok : C.line)),
        ]),
        const SizedBox(width: 12),
        Expanded(child: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontWeight: FontWeight.bold, color: done ? C.ink : C.inkSoft)),
            Text(at, style: const TextStyle(fontSize: 12, color: C.inkSoft)),
          ]),
        )),
      ]),
    );
  }
}

/// KHQR code, or ABA / Wing reference; "I have paid" lets staff confirm (same as the website's showPayment)
void showPayment(BuildContext context, Map order, Map pay, VoidCallback onDone) {
  final ref = TextEditingController();
  final type = toS(pay['type']);
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Payment: ${type.toUpperCase()}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('Thank you for your order! ${toS(order['order_no'])}'),
          const SizedBox(height: 14),
          if (type == 'khqr') ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.danger, width: 2)),
              child: Column(children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(color: C.danger, borderRadius: BorderRadius.circular(8)),
                  child: const Text('KHQR', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                const SizedBox(height: 10),
                QrImageView(data: toS(pay['qr']), size: 220, backgroundColor: Colors.white),
                Text(app.money(pay['amount']), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                Text('${app.riel(pay['amount'])} · ${toS(pay['account'])}', style: const TextStyle(color: C.inkSoft)),
              ]),
            ),
            const SizedBox(height: 8),
            const Text('Scan to pay with any Bakong / KHQR bank app', style: TextStyle(color: C.inkSoft)),
            const Text('Tip: take a screenshot, then open it from your bank app.', style: TextStyle(fontSize: 12, color: C.inkSoft)),
          ] else
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
              _row('Pay to', toS(pay['merchant'])),
              _row('Amount', '${app.money(pay['amount'])}  ·  ${app.riel(pay['amount'])}'),
              _row('Reference', toS(pay['reference'])),
              const SizedBox(height: 6),
              Text('Open your ${type.toUpperCase()} app, pay the amount with the reference, then press “I have paid”.', style: const TextStyle(color: C.inkSoft)),
            ]))),
          const SizedBox(height: 12),
          TextField(controller: ref, maxLength: 80, decoration: const InputDecoration(labelText: 'Transaction ID (optional)')),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Pay later'))),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.check),
                label: const Text('I have paid'),
                onPressed: () async {
                  final r = await attempt(ctx, () => Api.post('/my/orders/${toI(order['id'])}/paid', {'reference': ref.text.trim().isEmpty ? null : ref.text.trim()}));
                  if (r == null || !ctx.mounted) return;
                  Navigator.pop(ctx);
                  toast(context, 'Thank you! The shop will confirm your payment shortly.');
                  onDone();
                },
              ),
            ),
          ]),
        ]),
      ),
    ),
  );
}

Widget _row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [SizedBox(width: 90, child: Text(k, style: const TextStyle(color: C.inkSoft))), Expanded(child: SelectableText(v, style: const TextStyle(fontWeight: FontWeight.w600)))]),
    );

Future<String?> askText(BuildContext context, String title, String hint, String okLabel) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, maxLength: 255, maxLines: 2, decoration: InputDecoration(hintText: hint, labelText: 'Reason *')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: C.danger),
          onPressed: () { if (c.text.trim().isNotEmpty) Navigator.pop(ctx, c.text.trim()); },
          child: Text(okLabel),
        ),
      ],
    ),
  );
}

void reviewForm(BuildContext context, int productId, String name, VoidCallback done) {
  int rating = 5;
  final comment = TextEditingController();
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text('Write a review: $name'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var n = 1; n <= 5; n++)
              IconButton(icon: Icon(n <= rating ? Icons.star_rounded : Icons.star_outline_rounded, color: C.gold, size: 32), onPressed: () => set(() => rating = n)),
          ]),
          TextField(controller: comment, maxLines: 3, maxLength: 2000, decoration: const InputDecoration(labelText: 'Comment')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final r = await attempt(ctx, () => Api.post('/reviews', {'product_id': productId, 'rating': rating, 'comment': comment.text.trim().isEmpty ? null : comment.text.trim()}));
              if (r == null || !ctx.mounted) return;
              Navigator.pop(ctx);
              toast(context, 'Thank you for your review!');
              done();
            },
            child: const Text('Send'),
          ),
        ],
      ),
    ),
  );
}

void returnForm(BuildContext context, int orderId, int itemId, int max, String name, VoidCallback done) {
  int qty = 1;
  final reason = TextEditingController();
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text('Request return: $name'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const Text('Quantity'),
            const Spacer(),
            IconButton(icon: const Icon(Icons.remove), onPressed: qty > 1 ? () => set(() => qty--) : null),
            Text('$qty'),
            IconButton(icon: const Icon(Icons.add), onPressed: qty < max ? () => set(() => qty++) : null),
          ]),
          TextField(controller: reason, maxLines: 2, maxLength: 255, decoration: const InputDecoration(labelText: 'Reason *', hintText: 'Damaged on arrival, wrong colour…')),
          const Text('Returns are accepted within 7 days of delivery. The refund is paid after the shop receives the item.', style: TextStyle(fontSize: 12, color: C.inkSoft)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (reason.text.trim().isEmpty) return;
              final r = await attempt(ctx, () => Api.post('/my/orders/$orderId/return', {'order_item_id': itemId, 'quantity': qty, 'reason': reason.text.trim()}));
              if (r == null || !ctx.mounted) return;
              Navigator.pop(ctx);
              toast(context, 'Return request ${toS(r['return_no'])} sent');
              done();
            },
            child: const Text('Send'),
          ),
        ],
      ),
    ),
  );
}
