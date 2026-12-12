// Tos Decor mobile app — the Client side of the Tos Decor website (same Laravel API, same flow).
import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/account.dart';
import 'screens/cart.dart';
import 'screens/home.dart';
import 'screens/shop.dart';
import 'widgets.dart';

/// Which bottom tab is open (other screens can switch it, e.g. "Go to cart").
final tab = ValueNotifier<int>(0);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.load();
  runApp(const TosDecorApp());
}

class TosDecorApp extends StatelessWidget {
  const TosDecorApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Tos Decor',
        debugShowCheckedModeBanner: false,
        theme: tosTheme(),
        home: const Shell(),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  @override
  void initState() {
    super.initState();
    Api.loadSettings().then((_) => setState(() {})).catchError((_) {});
    Api.refreshCartCount();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: tab,
      builder: (context, i, _) => Scaffold(
        body: switch (i) {
          0 => const HomeScreen(),
          1 => const ShopScreen(),
          2 => const CartScreen(),
          _ => const AccountScreen(),
        },
        bottomNavigationBar: ListenableBuilder(
          listenable: app,
          builder: (context, _) => NavigationBar(
            selectedIndex: i,
            backgroundColor: Colors.white,
            indicatorColor: C.goldSoft,
            onDestinationSelected: (n) => tab.value = n,
            destinations: [
              const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: C.brand), label: 'Home'),
              const NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront, color: C.brand), label: 'Shop'),
              NavigationDestination(
                icon: Badge(isLabelVisible: app.cartCount > 0, label: Text('${app.cartCount}'), child: const Icon(Icons.shopping_cart_outlined)),
                selectedIcon: Badge(isLabelVisible: app.cartCount > 0, label: Text('${app.cartCount}'), child: const Icon(Icons.shopping_cart, color: C.brand)),
                label: 'Cart',
              ),
              const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: C.brand), label: 'Account'),
            ],
          ),
        ),
      ),
    );
  }
}
