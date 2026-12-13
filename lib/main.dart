import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

final supabase = Supabase.instance.client;

const _supabaseUrl = 'https://ocoudjccmvybcmyzqzso.supabase.co';
const _serviceRoleKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9jb3VkamNjbXZ5YmNteXpxenNvIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc5MzM3MTQzOCwiZXhwIjoyMTA4OTQ3NDM4fQ.7jlINTTjBBVgei-s4qgHM5jqUBik-GG8_-YnUtL4VyY';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://ocoudjccmvybcmyzqzso.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9jb3VkamNjbXZ5YmNteXpxenNvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTMzNzE0MzgsImV4cCI6MjEwODk0NzQzOH0.F_8hVneSutxUXkPDzXDDgfc7vT-SAfFa4Bkw9_Hkkl8',
  );

  runApp(const ParcelApp());
}

const Color pink = Color(0xFFAC579C);
const Color darkPink = Color(0xFF91485C);
const Color softPink = Color(0xFFFFF4FC);
const Color pageBg = Colors.white;
const Color muted = Color(0xFF888994);
const Color primaryPurple = Color(0xFF884271);

/// Preferensi mode pengantaran global Parselin: 'Pickup' atau 'Delivery'
final ValueNotifier<String> appDeliveryPreference = ValueNotifier<String>('Pickup');

class CartItem {
  final String name;
  final String? price;
  final String? imageAsset;
  final String? category;
  final String? description;
  final int quantity;

  const CartItem({
    required this.name,
    this.price,
    this.imageAsset,
    this.category,
    this.description,
    this.quantity = 1,
  });

  CartItem copyWith({int? quantity}) {
    return CartItem(
      name: name,
      price: price,
      imageAsset: imageAsset,
      category: category,
      description: description,
      quantity: quantity ?? this.quantity,
    );
  }
}

class AppRoutes {
  static const String root = '/';
  static const String home = '/home';
  static const String cart = '/cart';
  static const String ringkas = '/ringkas';
  static const String history = '/history';
  static const String profile = '/profile';
  static const String productDetail = '/product-detail';
  static const String checkout = '/checkout';
  static const String tracking = '/tracking';
  static const String login = '/login';
  static const String admin = '/admin';
}

class ParcelApp extends StatelessWidget {
  const ParcelApp({super.key});

  bool _isAdminUser() {
    final user = supabase.auth.currentUser;
    if (user == null) return false;
    return (user.userMetadata?['role']?.toString() == 'admin') ||
        (user.appMetadata['role']?.toString() == 'admin') ||
        user.email == 'admin@parselin.com';
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Parselin App',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: pageBg,
        fontFamily: 'Arial',
        colorScheme: ColorScheme.fromSeed(seedColor: pink),
      ),
      initialRoute: AppRoutes.root,
      routes: {
        AppRoutes.root: (context) =>
            _isAdminUser() ? const AdminMainScreen() : const MainScreen(initialIndex: 0),
        AppRoutes.home: (context) => const MainScreen(initialIndex: 0),
        AppRoutes.cart: (context) => const MainScreen(initialIndex: 1),
        AppRoutes.ringkas: (context) => const MainScreen(initialIndex: 2),
        AppRoutes.history: (context) => const MainScreen(initialIndex: 3),
        AppRoutes.profile: (context) => const MainScreen(initialIndex: 4),
        AppRoutes.productDetail: (context) => const ProductDetailPage(),
        AppRoutes.login: (context) => const LoginPage(),
        AppRoutes.admin: (context) => const AdminMainScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == AppRoutes.checkout) {
          final args = settings.arguments;
          if (args is Map<String, dynamic>) {
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => CheckoutPage(
                items: (args['items'] as List<CartItem>?) ?? const [],
                totalPrice: (args['totalPrice'] as num?)?.toDouble() ?? 0.0,
                onOrderSuccess: args['onOrderSuccess'] as VoidCallback?,
              ),
            );
          }
        } else if (settings.name == AppRoutes.tracking) {
          final order = settings.arguments;
          if (order is AppOrder) {
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => OrderTrackingPage(order: order),
            );
          }
        }
        return null;
      },
    );
  }
}

class MainScreen extends StatefulWidget {
  final int initialIndex;
  const MainScreen({super.key, this.initialIndex = 0});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int selectedIndex = widget.initialIndex;
  final List<CartItem> cartItems = [];
  String _selectedCartCategory = 'Semua';

  bool _isBarangCatalog = false;

  void _openCategoryInCart(String category, {bool isBarang = false}) {
    setState(() {
      _isBarangCatalog = isBarang;
      _selectedCartCategory = category;
      selectedIndex = 1;
    });
  }

  void _requireLogin(String message, {VoidCallback? onLoggedIn}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        backgroundColor: darkPink,
      ),
    );
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    ).then((_) {
      if (mounted) {
        setState(() {});
        if (supabase.auth.currentUser != null && onLoggedIn != null) {
          onLoggedIn();
        }
      }
    });
  }

  void _addToCart(CartItem item, {int? quantity, bool navigateToCart = true}) {
    if (supabase.auth.currentUser == null) {
      _requireLogin('Silakan login terlebih dahulu untuk menambah ke keranjang');
      return;
    }
    setState(() {
      final existingIndex = cartItems.indexWhere(
        (cartItem) => cartItem.name == item.name,
      );
      final addQty = quantity ?? (item.quantity > 0 ? item.quantity : 1);
      if (existingIndex == -1) {
        cartItems.add(item.copyWith(quantity: addQty));
      } else {
        cartItems[existingIndex] = cartItems[existingIndex].copyWith(
          quantity: cartItems[existingIndex].quantity + addQty,
        );
      }
      if (navigateToCart) {
        selectedIndex = 1;
      }
    });
  }

  void _changeCartQuantity(String itemName, int change) {
    setState(() {
      final itemIndex = cartItems.indexWhere(
        (cartItem) => cartItem.name == itemName,
      );
      if (itemIndex == -1) return;

      final newQuantity = cartItems[itemIndex].quantity + change;
      if (newQuantity <= 0) {
        cartItems.removeAt(itemIndex);
      } else {
        cartItems[itemIndex] = cartItems[itemIndex].copyWith(
          quantity: newQuantity,
        );
      }
    });
  }

  void _removeCartItem(String itemName) {
    setState(() {
      cartItems.removeWhere((item) => item.name == itemName);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        onAddToCart: (item) => _addToCart(item, navigateToCart: false),
        onBuyNow: (item) => _addToCart(item, navigateToCart: true),
        onSelectCategory: (cat) => _openCategoryInCart(cat, isBarang: false),
        onSelectBarangCategory: (cat) => _openCategoryInCart(cat, isBarang: true),
      ),
      CartPage(
        items: cartItems,
        initialCategory: _selectedCartCategory,
        isBarangCatalog: _isBarangCatalog,
        onCategoryChanged: (cat) {
          setState(() => _selectedCartCategory = cat);
        },
        onIncrease: (name) => _changeCartQuantity(name, 1),
        onDecrease: (name) => _changeCartQuantity(name, -1),
        onRemove: _removeCartItem,
        onAddPackage: (item, qty) =>
            _addToCart(item, quantity: qty, navigateToCart: false),
        onOrderSuccess: () {
          setState(() {
            cartItems.clear();
            selectedIndex = 3;
          });
        },
      ),
      RingkasPage(
        onAddToCart: (item) => _addToCart(item, navigateToCart: true),
      ),
      const HistoryPage(),
      const ProfilePage(),
    ];

    return Scaffold(
      drawer: _buildAppDrawer(context),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.viewPaddingOf(context).top,
            child: ColoredBox(
              color: selectedIndex == 1
                  ? const Color(0xFFEABFE5)
                  : selectedIndex == 4
                  ? const Color(0xFFFFE6EF)
                  : const Color(0xFFFFF9FF),
            ),
          ),
          SafeArea(
            top: selectedIndex != 1 && selectedIndex != 4,
            bottom: false,
            child: IndexedStack(index: selectedIndex, children: pages),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
          12,
          12,
          12,
          MediaQuery.viewPaddingOf(context).bottom + 10,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color(0xFFFCE5FA),
              Color(0xFFFDEAF4),
              Color(0xFFFFEAE9),
            ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF9C5C96).withValues(alpha: 0.12),
              blurRadius: 12,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _navItem(0, 'Beranda'),
            _navItem(1, 'Keranjang'),
            _navItem(2, 'Ringkas'),
            _navItem(3, 'Riwayat'),
            _navItem(4, 'Profile'),
          ],
        ),
      ),
    );
  }

  Widget _buildAppDrawer(BuildContext context) {
    final user = supabase.auth.currentUser;
    final userName = _safeString(user?.userMetadata?['full_name']).isNotEmpty
        ? _safeString(user?.userMetadata?['full_name'])
        : (_safeString(DemoAccount.name).isNotEmpty ? DemoAccount.name! : 'Pelanggan Parselin');
    final userEmail = user?.email ?? DemoAccount.email ?? 'Tamu (Belum Login)';

    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 24, 20, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF91485C), Color(0xFFAC579C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: softPink,
                  child: Icon(Icons.card_giftcard_rounded, color: darkPink, size: 30),
                ),
                const SizedBox(height: 12),
                Text(
                  userName,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  userEmail,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _drawerTile(
                  icon: Icons.home_outlined,
                  title: 'Beranda Utama',
                  routeLabel: AppRoutes.home,
                  selected: selectedIndex == 0,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => selectedIndex = 0);
                  },
                ),
                _drawerTile(
                  icon: Icons.shopping_cart_outlined,
                  title: 'Katalog & Keranjang',
                  routeLabel: AppRoutes.cart,
                  selected: selectedIndex == 1,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => selectedIndex = 1);
                  },
                ),
                _drawerTile(
                  icon: Icons.auto_awesome_outlined,
                  title: 'Studio Ringkas AI',
                  routeLabel: AppRoutes.ringkas,
                  selected: selectedIndex == 2,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => selectedIndex = 2);
                  },
                ),
                _drawerTile(
                  icon: Icons.receipt_long_outlined,
                  title: 'Riwayat & Lacak Pesanan',
                  routeLabel: AppRoutes.history,
                  selected: selectedIndex == 3,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => selectedIndex = 3);
                  },
                ),
                _drawerTile(
                  icon: Icons.person_outline,
                  title: 'Profil Pengguna',
                  routeLabel: AppRoutes.profile,
                  selected: selectedIndex == 4,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => selectedIndex = 4);
                  },
                ),
                const Divider(height: 24),
                ListTile(
                  leading: const Icon(Icons.local_shipping_outlined, color: darkPink),
                  title: const Text('Mode Layanan Pengiriman', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: ValueListenableBuilder<String>(
                    valueListenable: appDeliveryPreference,
                    builder: (_, mode, __) => Text('Aktif: $mode', style: const TextStyle(fontSize: 11, color: pink)),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    showDeliveryInfoSheet(context, appDeliveryPreference.value);
                  },
                ),
                if (user == null)
                  ListTile(
                    leading: const Icon(Icons.login, color: darkPink),
                    title: const Text('Login / Masuk Akun', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushNamed(context, AppRoutes.login);
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawerTile({
    required IconData icon,
    required String title,
    required String routeLabel,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: selected ? darkPink : muted),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.bold : FontWeight.w500,
          color: selected ? darkPink : const Color(0xFF2C2C2C),
        ),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: selected ? softPink : const Color(0xFFF3F3F3),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          routeLabel,
          style: TextStyle(fontSize: 9.5, color: selected ? darkPink : muted, fontFamily: 'monospace'),
        ),
      ),
      selected: selected,
      onTap: onTap,
    );
  }

  Widget _navItem(int index, String label) {
    final active = selectedIndex == index;
    const inactiveColor = Color(0xFF9C5C96);
    const activeColor = Color(0xFFFF3B30);
    final itemColor = active ? activeColor : inactiveColor;

    final iconWidget = index == 2
        ? Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: active ? activeColor : inactiveColor,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFFFBF7), width: 3.5),
              boxShadow: [
                BoxShadow(
                  color: (active ? activeColor : inactiveColor)
                      .withValues(alpha: 0.24),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: CustomPaint(
                size: const Size(26, 26),
                painter: NavIconPainter(index: index, color: Colors.white),
              ),
            ),
          )
        : CustomPaint(
            size: const Size(30, 30),
            painter: NavIconPainter(
              index: index,
              color: itemColor,
            ),
          );

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (index != 0 && supabase.auth.currentUser == null) {
            _requireLogin('Silakan login terlebih dahulu untuk mengakses menu $label', onLoggedIn: () {
              setState(() => selectedIndex = index);
            });
            return;
          }
          setState(() => selectedIndex = index);
        },
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 48, child: Center(child: iconWidget)),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                color: itemColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NavIconPainter extends CustomPainter {
  final int index;
  final Color color;

  const NavIconPainter({required this.index, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (index) {
      case 0:
        // Pentagon house outline + horizontal dash at bottom center
        final home = Path()
          ..moveTo(10.6, 4.4)
          ..quadraticBezierTo(12.0, 3.2, 13.4, 4.4)
          ..lineTo(19.0, 9.0)
          ..quadraticBezierTo(20.4, 10.2, 20.0, 12.0)
          ..lineTo(18.6, 17.6)
          ..quadraticBezierTo(18.1, 19.6, 16.0, 19.6)
          ..lineTo(8.0, 19.6)
          ..quadraticBezierTo(5.9, 19.6, 5.4, 17.6)
          ..lineTo(4.0, 12.0)
          ..quadraticBezierTo(3.6, 10.2, 5.0, 9.0)
          ..close();
        canvas.drawPath(home, stroke);
        canvas.drawLine(const Offset(10.6, 15.8), const Offset(13.4, 15.8), stroke);
      case 1:
        // Shopping cart with inner line & solid circular wheels
        final cart = Path()
          ..moveTo(3.2, 4.2)
          ..lineTo(5.2, 4.2)
          ..lineTo(7.4, 14.8)
          ..quadraticBezierTo(7.8, 16.4, 9.6, 16.4)
          ..lineTo(17.2, 16.4)
          ..quadraticBezierTo(18.8, 16.4, 19.3, 14.9)
          ..lineTo(20.8, 8.8)
          ..quadraticBezierTo(21.1, 7.6, 19.8, 7.6)
          ..lineTo(6.0, 7.6);
        canvas.drawPath(cart, stroke);
        canvas.drawLine(const Offset(10.4, 13.4), const Offset(14.8, 13.4), stroke);
        canvas.drawCircle(const Offset(10.2, 19.6), 1.8, fill);
        canvas.drawCircle(const Offset(16.2, 19.6), 1.8, fill);
      case 2:
        // 3 clean 4-pointed sparkles inside the purple center circle
        Path starPath(double cx, double cy, double rOuter, double rInner) {
          return Path()
            ..moveTo(cx, cy - rOuter)
            ..quadraticBezierTo(cx + rInner * 0.4, cy - rInner * 0.4, cx + rOuter, cy)
            ..quadraticBezierTo(cx + rInner * 0.4, cy + rInner * 0.4, cx, cy + rOuter)
            ..quadraticBezierTo(cx - rInner * 0.4, cy + rInner * 0.4, cx - rOuter, cy)
            ..quadraticBezierTo(cx - rInner * 0.4, cy - rInner * 0.4, cx, cy - rOuter)
            ..close();
        }
        final sparkleStroke = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(starPath(10.0, 13.2, 5.4, 2.0), sparkleStroke);
        canvas.drawPath(starPath(17.0, 7.8, 3.0, 1.1), fill);
        canvas.drawPath(starPath(16.6, 16.8, 2.4, 0.9), fill);
      case 3:
        // Clock circle + L-shaped hands (12 & 3)
        canvas.drawCircle(const Offset(12, 12), 8.6, stroke);
        canvas.drawLine(const Offset(12, 7.4), const Offset(12, 12.2), stroke);
        canvas.drawLine(const Offset(12, 12.2), const Offset(15.6, 12.2), stroke);
      case 4:
        // Profile head circle + curved shoulders
        canvas.drawCircle(const Offset(12, 7.6), 3.5, stroke);
        final shoulders = Path()
          ..moveTo(4.8, 19.8)
          ..quadraticBezierTo(5.6, 14.0, 12.0, 14.0)
          ..quadraticBezierTo(18.4, 14.0, 19.2, 19.8);
        canvas.drawPath(shoulders, stroke);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant NavIconPainter oldDelegate) {
    return oldDelegate.index != index || oldDelegate.color != color;
  }
}

// HEADER & WEATHER

class WeatherIcon extends StatelessWidget {
  final double size;
  const WeatherIcon({super.key, this.size = 52});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/ikon/cuaca.png',
      height: size,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      errorBuilder: (_, __, ___) => SizedBox(
        width: size,
        height: size,
        child: const Icon(Icons.wb_cloudy_rounded, color: Colors.amber),
      ),
    );
  }
}

class AppHeader extends StatefulWidget {
  final bool showSearch;
  final String? greeting;

  const AppHeader({super.key, this.showSearch = true, this.greeting});

  @override
  State<AppHeader> createState() => _AppHeaderState();
}

class _AppHeaderState extends State<AppHeader> {
  String _displayName = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserName();
  }

  Future<void> _loadUserName() async {
    String name = '';

    final user = supabase.auth.currentUser;

    // 1. Coba ambil dari Supabase user (profiles table & userMetadata) jika ada session
    if (user != null) {
      try {
        final profileData = await supabase
            .from('profiles')
            .select('full_name')
            .eq('id', user.id)
            .maybeSingle();
        final profileName = profileData?['full_name'] as String?;
        if (profileName != null && profileName.trim().isNotEmpty) {
          name = profileName.trim();
        }
      } catch (_) {}

      if (name.isEmpty) {
        final metaName =
            (user.userMetadata?['full_name'] as String?) ??
            (user.userMetadata?['name'] as String?);
        if (metaName != null && metaName.trim().isNotEmpty) {
          name = metaName.trim();
        }
      }

      if (name.isEmpty) {
        try {
          final session = await supabase.auth.refreshSession();
          final refreshedUser = session.user;
          final refreshedName =
              (refreshedUser?.userMetadata?['full_name'] as String?) ??
              (refreshedUser?.userMetadata?['name'] as String?);
          if (refreshedName != null && refreshedName.trim().isNotEmpty) {
            name = refreshedName.trim();
          }
        } catch (_) {}
      }
    }

    // 2. Cek DemoAccount.name (dari login/signup/reset password)
    if (name.isEmpty &&
        DemoAccount.name != null &&
        DemoAccount.name!.trim().isNotEmpty) {
      name = DemoAccount.name!.trim();
    }

    // 3. Jika masih kosong, coba ambil nama pengguna dari database profiles Supabase
    if (name.isEmpty) {
      try {
        final pList =
            await supabase.from('profiles').select('full_name').limit(1);
        if (pList.isNotEmpty && pList[0]['full_name'] != null) {
          final pName = pList[0]['full_name'].toString().trim();
          if (pName.isNotEmpty) {
            name = pName;
          }
        }
      } catch (_) {}
    }

    // 4. Jika masih belum ada, ekstrak nama dari email yang didaftarkan (contoh: haeqalhasan@gmail.com -> Haeqal)
    if (name.isEmpty) {
      final emailSource = DemoAccount.email ?? user?.email;
      if (emailSource != null && emailSource.contains('@')) {
        final rawUser = emailSource.split('@').first.replaceAll(RegExp(r'\d+'), '');
        if (rawUser.isNotEmpty) {
          name = rawUser[0].toUpperCase() + rawUser.substring(1);
        }
      }
    }

    // Simpan ke DemoAccount agar konsisten
    if (name.isNotEmpty) {
      DemoAccount.name = name;
    }

    if (mounted) {
      setState(() {
        _displayName = name;
        _isLoading = false;
      });
    }
  }

  String get _resolvedTitle {
    if (widget.greeting != null) return widget.greeting!;
    if (supabase.auth.currentUser == null) return 'Masuk / Login';
    if (_isLoading) return 'Memuat...';
    if (_displayName.isEmpty) return 'Hai, Pengguna';
    return 'Hai, $_displayName';
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = math.max(MediaQuery.paddingOf(context).top, 12.0) + 6.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9FF),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFAC579C).withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Aset cuaca 3D menempel rata kiri seperti rancangan Figma
          Positioned(
            left: 0,
            top: topPadding - 6,
            child: const WeatherIcon(size: 56),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, topPadding + 10, 16, 14),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () {
                        if (supabase.auth.currentUser == null) {
                          Navigator.pushNamed(context, AppRoutes.login).then((_) {
                            if (mounted) _loadUserName();
                          });
                        }
                      },
                      child: Container(
                        padding: supabase.auth.currentUser == null
                            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 4)
                            : EdgeInsets.zero,
                        decoration: supabase.auth.currentUser == null
                            ? BoxDecoration(
                                color: pink.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: pink.withOpacity(0.3)),
                              )
                            : null,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (supabase.auth.currentUser == null)
                              const Icon(Icons.login, size: 14, color: darkPink),
                            if (supabase.auth.currentUser == null)
                              const SizedBox(width: 4),
                            Text(
                              _resolvedTitle,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: supabase.auth.currentUser == null ? darkPink : const Color(0xFF2C2C2C),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Builder(
                      builder: (ctx) {
                        final hasDrawer = Scaffold.maybeOf(ctx)?.hasDrawer ?? false;
                        if (!hasDrawer) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => Scaffold.maybeOf(ctx)?.openDrawer(),
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: softPink,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: pink.withOpacity(0.25)),
                              ),
                              child: const Icon(Icons.menu_rounded, size: 18, color: darkPink),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                if (widget.showSearch) ...[
                  const SizedBox(height: 12),
                  Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.search, color: darkPink, size: 21),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Cari seserahan, souvenir, parcel dan lain lain',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const DeliveryModeSelectorWidget(fontSize: 10.5),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── WIDGET SELEKTOR INTERAKTIF: MELAYANI PICKUP VS DELIVERY ─────────────────

class DeliveryModeSelectorWidget extends StatelessWidget {
  final double fontSize;
  const DeliveryModeSelectorWidget({super.key, this.fontSize = 10.5});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appDeliveryPreference,
      builder: (context, currentMode, _) {
        final isPickup = currentMode == 'Pickup';
        final isDelivery = currentMode == 'Delivery';

        return Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              'Melayani',
              style: TextStyle(
                fontSize: fontSize,
                color: muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),

            // Opsi 1: Pickup
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  appDeliveryPreference.value = 'Pickup';
                  showDeliveryInfoSheet(context, 'Pickup');
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: isPickup ? pink.withOpacity(0.12) : Colors.white.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isPickup ? pink : Colors.grey.withOpacity(0.35),
                      width: isPickup ? 1.4 : 1.0,
                    ),
                    boxShadow: isPickup
                        ? [
                            BoxShadow(
                              color: pink.withOpacity(0.18),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isPickup ? pink : Colors.transparent,
                          border: Border.all(
                            color: isPickup ? pink : pink.withOpacity(0.7),
                            width: 1.8,
                          ),
                        ),
                        child: isPickup
                            ? const Icon(Icons.check, size: 9.5, color: Colors.white)
                            : null,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Pickup',
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: isPickup ? FontWeight.bold : FontWeight.w600,
                          color: isPickup ? darkPink : const Color(0xFF333333),
                        ),
                      ),
                      if (isPickup) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: pink,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Rp0',
                            style: TextStyle(
                              fontSize: 8,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(width: 8),

            // Opsi 2: Delivery
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  appDeliveryPreference.value = 'Delivery';
                  showDeliveryInfoSheet(context, 'Delivery');
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: isDelivery ? Colors.orange.withOpacity(0.14) : Colors.white.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDelivery ? Colors.orange : Colors.grey.withOpacity(0.35),
                      width: isDelivery ? 1.4 : 1.0,
                    ),
                    boxShadow: isDelivery
                        ? [
                            BoxShadow(
                              color: Colors.orange.withOpacity(0.20),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDelivery ? Colors.orange : Colors.transparent,
                          border: Border.all(
                            color: isDelivery ? Colors.orange : Colors.orange.withOpacity(0.7),
                            width: 1.8,
                          ),
                        ),
                        child: isDelivery
                            ? const Icon(Icons.check, size: 9.5, color: Colors.white)
                            : null,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Delivery',
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: isDelivery ? FontWeight.bold : FontWeight.w600,
                          color: isDelivery ? const Color(0xFFC2410C) : const Color(0xFF333333),
                        ),
                      ),
                      if (isDelivery) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: Colors.orange,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Kirim',
                            style: TextStyle(
                              fontSize: 8,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─── MODAL BOTTOM SHEET PENJELASAN & PENGATURAN MODE LAYANAN ─────────────────

void showDeliveryInfoSheet(BuildContext context, String initialMode) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isPickup = appDeliveryPreference.value == 'Pickup';
          final accentColor = isPickup ? darkPink : const Color(0xFFC2410C);

          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),

                // Switcher tabs di dalam bottom sheet
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            appDeliveryPreference.value = 'Pickup';
                            setSheetState(() {});
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: isPickup ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: isPickup
                                  ? [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.06),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.storefront_rounded,
                                  size: 18,
                                  color: isPickup ? pink : Colors.grey,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Pick Up (Ambil di Toko)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isPickup ? FontWeight.bold : FontWeight.w500,
                                    color: isPickup ? darkPink : Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            appDeliveryPreference.value = 'Delivery';
                            setSheetState(() {});
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: !isPickup ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: !isPickup
                                  ? [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.06),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.local_shipping_rounded,
                                  size: 18,
                                  color: !isPickup ? Colors.orange : Colors.grey,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Delivery (Kirim)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: !isPickup ? FontWeight.bold : FontWeight.w500,
                                    color: !isPickup ? const Color(0xFFC2410C) : Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                if (isPickup) ...[
                  // Detail Pick Up
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: softPink,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.storefront_rounded, color: pink, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Layanan Pick Up Aktif',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF222222)),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.green.shade200),
                                  ),
                                  child: Text(
                                    'Bebas Ongkir Rp 0',
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green.shade800),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'Ambil Sendiri di Toko',
                                  style: TextStyle(fontSize: 11, color: muted),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9F9FA),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Column(
                      children: [
                        _buildDeliveryInfoRow(
                          icon: Icons.location_on_rounded,
                          iconColor: pink,
                          title: 'Lokasi Pengambilan',
                          subtitle: 'Parselin Gallery & Studio\nJl. Kemang Raya No. 45, Mampang Prapatan, Jakarta Selatan',
                        ),
                        const Divider(height: 20),
                        _buildDeliveryInfoRow(
                          icon: Icons.access_time_rounded,
                          iconColor: pink,
                          title: 'Jam Operasional Pengambilan',
                          subtitle: 'Setiap Hari (Senin - Minggu): 08.00 - 20.00 WIB',
                        ),
                        const Divider(height: 20),
                        _buildDeliveryInfoRow(
                          icon: Icons.verified_rounded,
                          iconColor: Colors.green,
                          title: 'Keuntungan Pick Up',
                          subtitle: 'Bisa langsung cek & pastikan kerapian tata hias seserahan/mahar di tempat sebelum dibawa pulang (Gratis Ongkir).',
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // Detail Delivery
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.local_shipping_rounded, color: Colors.orange, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Layanan Delivery Aktif',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF222222)),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.orange.shade200),
                                  ),
                                  child: Text(
                                    'Diantar ke Alamat',
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.orange.shade900),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'Jangkauan Seluruh Indonesia',
                                  style: TextStyle(fontSize: 11, color: muted),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9F9FA),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Column(
                      children: [
                        _buildDeliveryInfoRow(
                          icon: Icons.shield_rounded,
                          iconColor: Colors.orange,
                          title: 'Proteksi Paket Spesial',
                          subtitle: 'Kemasan mika/akrilik dilapisi bubble wrap tebal berlapis & box kokoh berlabel Fragile Seserahan.',
                        ),
                        const Divider(height: 20),
                        _buildDeliveryInfoRow(
                          icon: Icons.electric_bolt_rounded,
                          iconColor: Colors.orange,
                          title: 'Pilihan Ekspedisi Kurir',
                          subtitle: 'Reguler (J&T Express / SiCepat), Sameday & Instan Courier (Jabodetabek).',
                        ),
                        const Divider(height: 20),
                        _buildDeliveryInfoRow(
                          icon: Icons.track_changes_rounded,
                          iconColor: Colors.blue,
                          title: 'Live Tracking Pesanan',
                          subtitle: 'Status pengiriman dapat dipantau langsung dari menu Riwayat & Lacak Status Pesanan.',
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Row(
                            children: [
                              Icon(
                                isPickup ? Icons.storefront_rounded : Icons.local_shipping_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  isPickup
                                      ? 'Mode Pick Up aktif (Bebas ongkir Rp 0 di Galeri Kemang)'
                                      : 'Mode Delivery aktif (Diantar kurir langsung ke alamat)',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                          backgroundColor: accentColor,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                    child: Text(
                      isPickup ? 'Terapkan Mode Pick Up (Rp 0)' : 'Terapkan Mode Delivery',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Widget _buildDeliveryInfoRow({
  required IconData icon,
  required Color iconColor,
  required String title,
  required String subtitle,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        margin: const EdgeInsets.only(top: 2),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 16, color: iconColor),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF333333)),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: Color(0xFF666666), height: 1.35),
            ),
          ],
        ),
      ),
    ],
  );
}

class CircleDot extends StatelessWidget {
  final Color color;
  const CircleDot({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 13,
      height: 13,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 1.6),
      ),
    );
  }
}

// ─── BOTTOM SHEET: PILIH JUMLAH PAKET & OPSI BELI ────────────────────────────

void showProductPackageSheet({
  required BuildContext context,
  required CartItem product,
  required Function(CartItem item, int quantity) onAddToCart,
  required Function(CartItem item, int quantity) onBuyNow,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ProductPackageSheetContent(
      product: product,
      onAddToCart: onAddToCart,
      onBuyNow: onBuyNow,
    ),
  );
}

class _ProductPackageSheetContent extends StatefulWidget {
  final CartItem product;
  final Function(CartItem item, int quantity) onAddToCart;
  final Function(CartItem item, int quantity) onBuyNow;

  const _ProductPackageSheetContent({
    required this.product,
    required this.onAddToCart,
    required this.onBuyNow,
  });

  @override
  State<_ProductPackageSheetContent> createState() =>
      _ProductPackageSheetContentState();
}

class _ProductPackageSheetContentState
    extends State<_ProductPackageSheetContent> {
  int _quantity = 1;

  double _getUnitPrice() {
    final clean = (widget.product.price ?? '0')
        .replaceAll('Rp', '')
        .replaceAll('.', '')
        .replaceAll(',', '')
        .replaceAll(' ', '');
    return double.tryParse(clean) ?? 0.0;
  }

  String _formatPrice(double price) {
    return 'Rp ${price.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
  }

  @override
  Widget build(BuildContext context) {
    final unitPrice = _getUnitPrice();
    final subtotal = unitPrice * _quantity;

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.viewPaddingOf(context).bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 72,
                  height: 72,
                  color: softPink,
                  child: widget.product.imageAsset != null
                      ? Image.asset(
                          widget.product.imageAsset!,
                          fit: BoxFit.contain,
                        )
                      : const Icon(Icons.card_giftcard, color: pink, size: 36),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.product.category != null)
                      Text(
                        widget.product.category!,
                        style: const TextStyle(
                          fontSize: 10,
                          color: pink,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    Text(
                      widget.product.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.product.price ?? "Rp 0"} / paket',
                      style: const TextStyle(
                        fontSize: 12,
                        color: darkPink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mau beli berapa paket?',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Tentukan kuantitas paket',
                    style: TextStyle(fontSize: 10, color: muted),
                  ),
                ],
              ),
              Container(
                decoration: BoxDecoration(
                  color: softPink,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2C0DB)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove, size: 16, color: darkPink),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      onPressed: _quantity > 1
                          ? () => setState(() => _quantity--)
                          : null,
                    ),
                    Container(
                      constraints: const BoxConstraints(minWidth: 42),
                      alignment: Alignment.center,
                      child: Text(
                        '$_quantity Paket',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: darkPink,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add, size: 16, color: darkPink),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      onPressed: () => setState(() => _quantity++),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFBF4FA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Subtotal ($_quantity Paket)',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  _formatPrice(subtotal),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: darkPink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushNamed(
                  context,
                  AppRoutes.productDetail,
                  arguments: {
                    'product': widget.product,
                    'quantity': _quantity,
                    'onAddToCart': widget.onAddToCart,
                    'onBuyNow': widget.onBuyNow,
                  },
                );
              },
              icon: const Icon(Icons.info_outline_rounded, size: 16, color: darkPink),
              label: const Text(
                'Lihat Detail Lengkap Produk (/product-detail)',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: darkPink),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onAddToCart(widget.product, _quantity);
                  },
                  icon: const Icon(Icons.add_shopping_cart, size: 16),
                  label: const Text(
                    'Tambah Keranjang',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: darkPink,
                    side: const BorderSide(color: darkPink, width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onBuyNow(widget.product, _quantity);
                  },
                  icon: const Icon(Icons.flash_on, size: 16),
                  label: const Text(
                    'Beli Sekarang',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: darkPink,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// BERANDA

class HomePage extends StatefulWidget {
  final ValueChanged<CartItem> onAddToCart;
  final ValueChanged<CartItem>? onBuyNow;
  final ValueChanged<String>? onSelectCategory;
  final ValueChanged<String>? onSelectBarangCategory;

  const HomePage({
    super.key,
    required this.onAddToCart,
    this.onBuyNow,
    this.onSelectCategory,
    this.onSelectBarangCategory,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<String> bannerImages = const [
    'assets/images/adds.png',
    'assets/images/adds2.png',
    'assets/images/adds3.png',
    'assets/images/adds4.png',
    'assets/images/adds5.png',
  ];

  final PageController _bannerController = PageController();
  late final Timer _bannerTimer;
  int _bannerIndex = 0;

  @override
  void initState() {
    super.initState();
    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_bannerController.hasClients) return;

      _bannerIndex = (_bannerIndex + 1) % bannerImages.length;
      _bannerController.animateToPage(
        _bannerIndex,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
    AdminRepository.init().then((_) {
      if (mounted) setState(() {});
    });
  }

  String _formatPrice(int number) {
    return number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
  }

  @override
  void dispose() {
    _bannerTimer.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  final List<String> categories = const [
    'Seserahan',
    'Hampers',
    'Mahar',
    'Kotak Cincin',
    'Souvenir',
  ];

  final List<String> categoryImages = const [
    'assets/ikon/ikonseserahan.png',
    'assets/ikon/ikonhampers.png',
    'assets/ikon/ikonmahar.png',
    'assets/ikon/ikonkotakcincin.png',
    'assets/ikon/ikonsouvenir.png',
  ];

  final List<String> products = const [
    'Facial wash',
    'Body lotion',
    'Alat sholat',
    'Cincin',
    'Bunga segar',
  ];

  final List<String> productImages = const [
    'assets/barang/facialwash.png',
    'assets/barang/bodylotion.png',
    'assets/barang/alatsholat.png',
    'assets/barang/cincin.png',
    'assets/barang/bungasegar.png',
  ];

  final List<String> productPrices = const [
    'Rp 110.000',
    'Rp 140.000',
    'Rp 230.000',
    'Rp 3.000.000',
    'Rp 230.000',
  ];

  void _openBuyPackageSheet(CartItem product) {
    if (supabase.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan login terlebih dahulu untuk melakukan aktivitas'),
          duration: Duration(seconds: 2),
          backgroundColor: darkPink,
        ),
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      return;
    }
    showProductPackageSheet(
      context: context,
      product: product,
      onAddToCart: (item, qty) {
        widget.onAddToCart(item.copyWith(quantity: qty));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${item.name} ($qty paket) ditambahkan ke keranjang'),
            duration: const Duration(seconds: 2),
            backgroundColor: darkPink,
          ),
        );
      },
      onBuyNow: (item, qty) {
        if (widget.onBuyNow != null) {
          widget.onBuyNow!(item.copyWith(quantity: qty));
        } else {
          widget.onAddToCart(item.copyWith(quantity: qty));
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppHeader(),
          SizedBox(
            height: 226,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: 0,
                  left: 14,
                  right: 14,
                  height: 154,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: PageView.builder(
                        controller: _bannerController,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: bannerImages.length,
                        itemBuilder: (context, index) {
                          return Image.asset(
                            bannerImages[index],
                            width: double.infinity,
                            height: 154,
                            fit: BoxFit.cover,
                          );
                        },
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 136,
                  left: 12,
                  right: 12,
                  height: 82,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(categories.length, (index) {
                      return SizedBox(
                        width: 66,
                        height: 78,
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          elevation: 0,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              final selectedCat = categories[index];
                              if (widget.onSelectCategory != null) {
                                widget.onSelectCategory!(selectedCat);
                              } else {
                                Navigator.pushNamed(context, AppRoutes.cart);
                              }
                            },
                            child: Container(
                              height: 78,
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFFF1E6EE)),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.06),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(2),
                                      child: Image.asset(
                                        categoryImages[index],
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    categories[index],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF333333),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle(title: 'Promo Bulan Ini'),
                const SizedBox(height: 10),
                ValueListenableBuilder<int>(
                  valueListenable: AdminRepository.productNotifier,
                  builder: (context, _, __) {
                  final bundlingItems = AdminRepository.products
                      .where((p) => !p.isHidden && p.category == 'Barang bundling')
                      .toList();
                  const promoOverrides = [
                    {
                      'category': 'Seserahan',
                      'title': 'Seserahan Bodycare',
                      'price': 'Rp 150.000',
                      'imageAsset': 'assets/promo/seserahan_bodycare.png',
                    },
                    {
                      'category': 'Hampers',
                      'title': 'Promo Hampers Bundling Cincin',
                      'price': 'Rp 350.000',
                      'imageAsset': 'assets/promo/hampers_bundling_cincin.png',
                    },
                  ];
                  final promoCount = math.min(2, bundlingItems.length);
                  return SizedBox(
                    height: 128,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: promoCount,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final item = bundlingItems[index];
                        final promo = promoOverrides[index];
                        return PromoCard(
                          category: promo['category']!,
                          title: promo['title']!,
                          price: promo['price']!,
                          imageAsset: promo['imageAsset']!,
                          onBuy: () => _openBuyPackageSheet(
                            CartItem(
                              name: item.name,
                              price: 'Rp ${_formatPrice(item.price.toInt())}',
                              imageAsset: item.imageUrl,
                              category: 'Bundling',
                            ),
                          ),
                        );
                      },
                    ),
                  );
                }),
                const SizedBox(height: 18),
                const SectionTitle(title: 'Pilih barang'),
                const SizedBox(height: 10),
                ValueListenableBuilder<int>(
                  valueListenable: AdminRepository.productNotifier,
                  builder: (context, _, __) {
                  final satuanItems = AdminRepository.products
                      .where((p) => !p.isHidden && p.category == 'Barang satuan')
                      .toList();
                  const pilihBarangImages = [
                    'assets/pilih_barang/Gambar_Alat Sholat.png',
                    'assets/pilih_barang/Gambar_Bodycare.png',
                    'assets/pilih_barang/Gambar_Bunga Segar.png',
                    'assets/pilih_barang/Gambar_Fashion dan Kain.png',
                    'assets/pilih_barang/Gambar_Perhiasan.png',
                  ];
                  const pilihBarangNames = [
                    'Alat Sholat',
                    'Bodycare',
                    'Bunga Segar',
                    'Fashion dan Kain',
                    'Perhiasan',
                  ];
                  final displayCount = math.min(5, satuanItems.length);
                  return Row(
                    children: List.generate(displayCount, (index) {
                      final item = satuanItems[index];
                      final displayImage = pilihBarangImages[index];
                      final displayName = pilihBarangNames[index];
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: index < displayCount - 1 ? 8 : 0),
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            elevation: 0,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                final targetCat = displayName == 'Fashion dan Kain'
                                    ? 'Fashion & Kain'
                                    : displayName;
                                widget.onSelectBarangCategory?.call(targetCat);
                              },
                              child: Container(
                                height: 82,
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: const Color(0xFFEFE4EC)),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.04),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: _buildUniversalImage(
                                          displayImage,
                                          width: 44,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF333333),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  );
                }),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFF0FA), Color(0xFFF8E7F5)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: const Color(0xFFF1D4EB)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFAC579C).withOpacity(0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: softPink,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(Icons.auto_awesome, color: darkPink, size: 14),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'STUDIO RANGKAI INTERAKTIF',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: darkPink,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Buat Parcel Impianmu',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2C2C2C),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Susun sendiri isi seserahan, pilih kotak & dekorasi dalam 3 menit.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF555555), height: 1.4),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: darkPink,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            elevation: 1,
                          ),
                          onPressed: () {
                            Navigator.pushNamed(context, AppRoutes.ringkas);
                          },
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Mulai rangkai',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                              SizedBox(width: 6),
                              Icon(Icons.arrow_forward, size: 16),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _safeString(dynamic val) {
  if (val == null) return '';
  final s = val.toString().trim();
  if (s.isEmpty || s == 'null' || s == 'undefined') return '';
  return s;
}

Widget _buildUniversalImage(dynamic srcVal, {double? width, double? height, BoxFit fit = BoxFit.cover}) {
  final src = _safeString(srcVal);
  if (src.isEmpty) {
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFFFF4FC),
      child: const Icon(Icons.card_giftcard, size: 36, color: Color(0xFFC6A58D)),
    );
  }
  if (src.startsWith('assets/')) {
    return Image.asset(
      src,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => Container(
        color: const Color(0xFFFFF4FC),
        child: const Icon(Icons.card_giftcard, size: 36, color: Color(0xFFC6A58D)),
      ),
    );
  }
  if (src.startsWith('data:image')) {
    try {
      final b64 = src.split(',').last;
      return Image.memory(
        base64Decode(b64),
        width: width,
        height: height,
        fit: fit,
      );
    } catch (_) {}
  }
  if (src.startsWith('http')) {
    return Image.network(
      src,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => Container(
        color: const Color(0xFFFFF4FC),
        child: const Icon(Icons.card_giftcard, size: 36, color: Color(0xFFC6A58D)),
      ),
    );
  }
  return Image.asset(
    src,
    width: width,
    height: height,
    fit: fit,
    errorBuilder: (_, __, ___) => Container(
      color: const Color(0xFFFFF4FC),
      child: const Icon(Icons.card_giftcard, size: 36, color: Color(0xFFC6A58D)),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  final String title;
  const SectionTitle({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: darkPink,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Color(0xFF2C2C2C),
          ),
        ),
      ],
    );
  }
}

class PromoCard extends StatelessWidget {
  final String category;
  final String title;
  final String price;
  final String? imageAsset;
  final VoidCallback onBuy;

  const PromoCard({
    super.key,
    required this.category,
    required this.title,
    required this.price,
    required this.onBuy,
    this.imageAsset,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 0,
      child: InkWell(
        onTap: onBuy,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 290,
          height: 128,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEFE4EC)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: softPink,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            category,
                            style: const TextStyle(
                              color: darkPink,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C2C2C),
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          price,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: darkPink,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 28,
                      child: OutlinedButton(
                        onPressed: onBuy,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(60, 28),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          side: const BorderSide(color: pink, width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Pilih Paket',
                          style: TextStyle(
                            color: darkPink,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 95,
                  height: 108,
                  color: const Color(0xFFFBF6FA),
                  child: _buildUniversalImage(
                    imageAsset,
                    width: 95,
                    height: 108,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── HALAMAN DETAIL PRODUK (MENERIMA DATA MELALUI ROUTE ARGUMENTS) ───────────

class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({super.key});

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  int _quantity = 1;
  bool _initialized = false;
  late CartItem _product;
  Function(CartItem item, int quantity)? _onAddToCart;
  Function(CartItem item, int quantity)? _onBuyNow;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is CartItem) {
        _product = args;
        _quantity = args.quantity > 0 ? args.quantity : 1;
      } else if (args is Map<String, dynamic>) {
        _product = (args['product'] as CartItem?) ??
            const CartItem(
              name: 'Seserahan Pernikahan Aesthetic',
              price: 'Rp 150.000',
              imageAsset: 'assets/promo/promoseserahan.png',
              category: 'Seserahan',
            );
        _quantity = (args['quantity'] as int?) ?? 1;
        _onAddToCart = args['onAddToCart'] as Function(CartItem, int)?;
        _onBuyNow = args['onBuyNow'] as Function(CartItem, int)?;
      } else {
        _product = const CartItem(
          name: 'Seserahan Pernikahan Aesthetic',
          price: 'Rp 150.000',
          imageAsset: 'assets/promo/promoseserahan.png',
          category: 'Seserahan',
        );
      }
      _initialized = true;
    }
  }

  double _getUnitPrice() {
    final clean = (_product.price ?? '0')
        .replaceAll('Rp', '')
        .replaceAll('.', '')
        .replaceAll(',', '')
        .replaceAll(' ', '');
    return double.tryParse(clean) ?? 0.0;
  }

  String _formatPrice(double price) {
    return 'Rp ${price.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
  }

  @override
  Widget build(BuildContext context) {
    final unitPrice = _getUnitPrice();
    final subtotal = unitPrice * _quantity;

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: softPink,
        foregroundColor: darkPink,
        elevation: 0,
        title: const Text(
          'Detail Produk',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              height: 240,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: _buildUniversalImage(_product.imageAsset, fit: BoxFit.contain),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: softPink,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _product.category ?? 'Paket Parselin',
                      style: const TextStyle(color: darkPink, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _product.name,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2C2C2C)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_product.price ?? "Rp 0"} / paket',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: darkPink),
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Deskripsi & Spesifikasi Paket',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _product.description != null && _product.description!.isNotEmpty
                        ? '${_product.description}\n\nDirangkai secara eksklusif oleh tim Parselin Gallery & Studio dengan wadah premium, dekorasi rapi, serta kemasan pelindung aman untuk layanan Pick Up maupun Delivery.'
                        : 'Paket ${_product.name} dirangkai secara eksklusif oleh tim Parselin Gallery & Studio dengan baki akrilik/kayu premium, dekorasi bunga artificial berkualitas tinggi, serta kemasan pelindung aman untuk layanan Pick Up maupun Delivery.',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF555555), height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Jumlah Paket:',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: softPink,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFE2C0DB)),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove, size: 16, color: darkPink),
                              onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                            ),
                            Text(
                              '$_quantity Paket',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: darkPink),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add, size: 16, color: darkPink),
                              onPressed: () => setState(() => _quantity++),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  _onAddToCart?.call(_product, _quantity);
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.add_shopping_cart, size: 16),
                label: const Text('Tambah Keranjang', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: darkPink,
                  side: const BorderSide(color: darkPink),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  if (_onBuyNow != null) {
                    Navigator.pop(context);
                    _onBuyNow!(_product, _quantity);
                  } else {
                    Navigator.pushReplacementNamed(
                      context,
                      AppRoutes.checkout,
                      arguments: {
                        'items': [_product.copyWith(quantity: _quantity)],
                        'totalPrice': subtotal,
                      },
                    );
                  }
                },
                icon: const Icon(Icons.flash_on, size: 16),
                label: Text('Beli (${_formatPrice(subtotal)})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: darkPink,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// RIWAYAT

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  @override
  void initState() {
    super.initState();
    AdminRepository.syncOrdersFromSupabase().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _showOrderDetailSheet(AppOrder order) {
    final orderNum = order.orderNumber;
    final items = order.items;
    final isPickup = order.deliveryType.toLowerCase().contains('pickup');
    final deliveryType = isPickup ? 'Pickup' : 'Delivery';
    final deliveryAddress = order.deliveryAddress;
    final paymentMethod = order.paymentMethod;
    final status = order.status;

    final totalVal = order.totalPrice;
    final totalFormatted = 'Rp ${totalVal.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';

    final shippingCost = order.shippingCost;
    final shippingFormatted = isPickup || shippingCost == 0.0
        ? 'Gratis (Rp 0)'
        : 'Rp ${shippingCost.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            Icon(
              isPickup ? Icons.storefront : Icons.local_shipping_outlined,
              color: darkPink,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Struk $orderNum',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 14),
                    SizedBox(width: 6),
                    Text(
                      'STATUS: PEMBAYARAN LUNAS',
                      style: TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _strukRow('Tipe Pengiriman', isPickup ? '🏬 Ambil Sendiri di Toko' : '🚚 Antar ke Alamat (Delivery)'),
              const SizedBox(height: 4),
              _strukRow('Status Pesanan', status),
              const SizedBox(height: 4),
              _strukRow('Metode Bayar', paymentMethod),
              const SizedBox(height: 4),
              _strukRow(
                isPickup ? 'Outlet Toko' : 'Alamat Kirim',
                deliveryAddress,
              ),
              if (order.pickupDate != null && order.pickupDate!.isNotEmpty) ...[
                const SizedBox(height: 4),
                _strukRow('Waktu Ambil', '${order.pickupDate} ${order.pickupTime ?? ""}'),
              ],
              if (order.adminNote != null && order.adminNote!.isNotEmpty) ...[
                const SizedBox(height: 4),
                _strukRow('Catatan Galeri', order.adminNote!),
              ],
              const Divider(height: 20),
              const Text('Daftar Item:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              ...items.map((item) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${item.name} × ${item.quantity}',
                          style: const TextStyle(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(item.price ?? 'Rp 0', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ],
                  ),
                );
              }),
              const Divider(height: 20),
              _strukRow('Ongkos Kirim', shippingFormatted),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Pembayaran', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  Text(totalFormatted, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: darkPink)),
                ],
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: darkPink,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => OrderTrackingPage(order: order)),
              );
            },
            icon: const Icon(Icons.timeline, size: 16),
            label: const Text('Buka Live Tracking'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup', style: TextStyle(color: Colors.grey)),
          ),
        ],
      ),
    );
  }

  Widget _strukRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('$label:', style: const TextStyle(fontSize: 11, color: Colors.grey)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  void _confirmOrderReceived(AppOrder order) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Row(
          children: [
            Icon(Icons.verified_rounded, color: Colors.green, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Konfirmasi Pesanan Selesai',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Apakah Anda sudah menerima seluruh paket pesanan dalam kondisi baik dan lengkap?',
              style: TextStyle(fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 16, color: darkPink),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No. Pesanan: ${order.orderNumber}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Belum', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await AdminRepository.updateOrderStatus(
                order.id,
                'Selesai',
                adminNote: 'Pesanan telah diterima dan diselesaikan oleh pelanggan.',
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Terima kasih! Pesanan ${order.orderNumber} telah selesai.'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('Ya, Sudah Diterima', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppHeader(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 5, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Riwayat Pembelian',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, size: 20, color: darkPink),
                      tooltip: 'Muat ulang',
                      onPressed: () async {
                        await AdminRepository.syncOrdersFromSupabase();
                        if (mounted) setState(() {});
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ValueListenableBuilder<int>(
                  valueListenable: AdminRepository.orderNotifier,
                  builder: (context, _, __) {
                    final orders = AdminRepository.orders;
                    if (orders.isNotEmpty) {
                      return Column(
                        children: orders.map((order) {
                          final items = order.items;
                          final itemName = items.isNotEmpty
                              ? '${items.first.name}${items.length > 1 ? ' + ${items.length - 1} lainnya' : ''}'
                              : 'Paket Belanja Parselin';
                          final totalVal = order.totalPrice;
                          final priceFormatted = 'Rp ${totalVal.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
                          final dateRaw = order.createdAt;
                          final dateStr = '${dateRaw.day.toString().padLeft(2, '0')}/${dateRaw.month.toString().padLeft(2, '0')}/${dateRaw.year}';

                          final isPickup = order.deliveryType.toLowerCase().contains('pickup');
                          final status = order.status;

                          Color statusColor;
                          if (status == 'Selesai') {
                            statusColor = Colors.green;
                          } else if (status.contains('Siap') || status.contains('Kirim')) {
                            statusColor = Colors.blue.shade700;
                          } else if (status == 'Dikerjakan') {
                            statusColor = Colors.purple.shade700;
                          } else {
                            statusColor = const Color(0xFFD97706); // Diterima / Baru
                          }

                          return Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: const Color(0xFFF0DCEE)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.03),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Top row: Icon, Order Number, Status
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: isPickup ? const Color(0xFFFFF7ED) : const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        isPickup ? Icons.storefront : Icons.local_shipping_outlined,
                                        color: isPickup ? const Color(0xFFC2410C) : const Color(0xFF1D4ED8),
                                        size: 24,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: isPickup ? const Color(0xFFFFF7ED) : const Color(0xFFEFF6FF),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  isPickup ? 'Pick Up Toko' : 'Delivery',
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.bold,
                                                    color: isPickup ? const Color(0xFFC2410C) : const Color(0xFF1D4ED8),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFE8F5E9),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: const Text(
                                                  'Pembayaran Lunas',
                                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.green),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            order.orderNumber,
                                            style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w500),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(dateStr, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: statusColor.withOpacity(0.12),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            status,
                                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const Divider(height: 18),
                                // Item preview & Price
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            itemName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            priceFormatted,
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: darkPink),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (order.adminNote != null && order.adminNote!.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFFBEB),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: const Color(0xFFFDE68A)),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.info_outline, size: 14, color: Color(0xFFD97706)),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Galeri: ${order.adminNote}',
                                            style: const TextStyle(fontSize: 10, color: Color(0xFF78350F)),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                // Action Buttons: Lacak Pesanan (Live Tracking) & Lihat Struk
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: darkPink,
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(vertical: 9),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => OrderTrackingPage(order: order),
                                            ),
                                          );
                                        },
                                        icon: const Icon(Icons.timeline_rounded, size: 16),
                                        label: const Text(
                                          'Lacak Pesanan',
                                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: darkPink,
                                        side: const BorderSide(color: Color(0xFFE2C4DC)),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      onPressed: () => _showOrderDetailSheet(order),
                                      icon: const Icon(Icons.receipt_long_outlined, size: 16),
                                      label: const Text(
                                        'Rincian',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ],
                                ),
                                if (order.status != 'Selesai' && (order.status == 'Siap Diambil' || order.status == 'Dikirim')) ...[
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF16A34A),
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(vertical: 9),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      onPressed: () => _confirmOrderReceived(order),
                                      icon: const Icon(Icons.check_circle_outline, size: 16),
                                      label: const Text(
                                        'Paket Sudah Diterima (Selesaikan)',
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }).toList(),
                      );
                    }

                    return Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFF0DCEE)),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.receipt_long_outlined, size: 48, color: Color(0xFFCBA8C9)),
                          SizedBox(height: 12),
                          Text(
                            'Belum Ada Riwayat Pesanan',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Pesanan yang sudah Anda bayar akan langsung tercatat dan dapat dilacak di sini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RatingStars extends StatelessWidget {
  final int rating;
  final ValueChanged<int> onChanged;

  const RatingStars({super.key, required this.rating, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...List.generate(5, (index) {
          final isSelected = index < rating;

          return SizedBox(
            width: 26,
            height: 28,
            child: IconButton(
              onPressed: () => onChanged(index + 1),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 26, height: 28),
              tooltip: 'Beri rating ${index + 1} dari 5',
              icon: Icon(
                isSelected ? Icons.star_rounded : Icons.star_outline_rounded,
                color: isSelected
                    ? const Color(0xFFE9A52E)
                    : const Color(0xFFD5C9D0),
                size: 21,
              ),
            ),
          );
        }),
        const SizedBox(width: 4),
        Text(
          '$rating/5',
          style: const TextStyle(
            color: darkPink,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// HALAMAN LIVE TRACKING PESANAN (USER SIDE)
// ============================================================================

class OrderTrackingPage extends StatefulWidget {
  final AppOrder order;
  const OrderTrackingPage({super.key, required this.order});

  @override
  State<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends State<OrderTrackingPage> {
  late String _orderId;

  @override
  void initState() {
    super.initState();
    _orderId = widget.order.id;
    AdminRepository.syncOrdersFromSupabase().then((_) {
      if (mounted) setState(() {});
    });
  }

  AppOrder get _currentOrder {
    final found = AdminRepository.orders.firstWhere(
      (o) => o.id == _orderId || o.orderNumber == widget.order.orderNumber,
      orElse: () => widget.order,
    );
    return found;
  }

  int _getStatusStepIndex(String status, bool isPickup) {
    final s = status.toLowerCase();
    if (s == 'selesai') return 4;
    if (s.contains('siap') || s.contains('kirim')) return 3;
    if (s.contains('kerja') || s.contains('rangkai') || s.contains('proses')) return 2;
    if (s.contains('terima') || s.contains('baru')) return 1;
    return 0; // Pembayaran Berhasil
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AdminRepository.orderNotifier,
      builder: (context, _, __) {
        final order = _currentOrder;
        final isPickup = order.deliveryType.toLowerCase().contains('pickup');
        final currentStep = _getStatusStepIndex(order.status, isPickup);

        return Scaffold(
          backgroundColor: const Color(0xFFFCF7FB),
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0.5,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 18, color: darkPink),
              onPressed: () => Navigator.pop(context),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Live Tracking Pesanan',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF2E1C2B)),
                ),
                Text(
                  order.orderNumber,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh, color: darkPink),
                tooltip: 'Perbarui Status',
                onPressed: () async {
                  await AdminRepository.syncOrdersFromSupabase();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Status tracking diperbarui!'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. HERO STATUS CARD
                _buildLiveHeroCard(order, currentStep, isPickup),
                const SizedBox(height: 14),

                // 2. LIVE ADMIN NOTE CALLOUT (jika ada catatan dari toko)
                if (order.adminNote != null && order.adminNote!.trim().isNotEmpty) ...[
                  _buildAdminLiveNoteBanner(order.adminNote!),
                  const SizedBox(height: 14),
                ],

                // 3. 5-STEP TIMELINE STEPPER
                _buildVisualTimelineStepper(currentStep, isPickup, order),
                const SizedBox(height: 16),

                // 4. INFO PENGIRIMAN / PENGAMBILAN
                _buildDeliveryDetailsCard(order, isPickup),
                const SizedBox(height: 16),

                // 5. RINCIAN BARANG & TOTAL BAYAR
                _buildItemsBreakdownCard(order),
                const SizedBox(height: 18),

                // 5.5 KONFIRMASI PENERIMAAN PAKET OLEH USER (HANYA USER YANG MENYELESAIKAN)
                _buildCustomerCompletionCard(order),
                const SizedBox(height: 18),

                // 6. ACTION BUTTONS
                OutlinedButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        title: const Row(
                          children: [
                            Icon(Icons.support_agent, color: darkPink),
                            SizedBox(width: 8),
                            Text('Hubungi Galeri Parselin', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ada pertanyaan tentang pesanan Anda? Customer care kami siap membantu.',
                              style: TextStyle(fontSize: 12),
                            ),
                            const SizedBox(height: 12),
                            _contactInfoTile(Icons.storefront, 'Galeri Parselin Kemang', 'Jl. Kemang Raya No. 45, Jakarta Selatan'),
                            const SizedBox(height: 6),
                            _contactInfoTile(Icons.phone, 'Hotline / WhatsApp', '+62 878-8120-5314'),
                            const SizedBox(height: 6),
                            _contactInfoTile(Icons.schedule, 'Jam Operasional', 'Setiap Hari: 08.00 - 20.00 WIB'),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Tutup', style: TextStyle(color: darkPink)),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.headset_mic_outlined, size: 18, color: darkPink),
                  label: const Text(
                    'Pusat Bantuan & Layanan Pelanggan',
                    style: TextStyle(color: darkPink, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: darkPink),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: darkPink,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text(
                    'Kembali ke Riwayat Pesanan',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLiveHeroCard(AppOrder order, int step, bool isPickup) {
    Color bgGradStart;
    Color bgGradEnd;
    IconData heroIcon;
    String statusTitle;
    String statusDesc;

    switch (step) {
      case 4:
        bgGradStart = const Color(0xFF1B5E20);
        bgGradEnd = const Color(0xFF43A047);
        heroIcon = Icons.verified_rounded;
        statusTitle = 'Pesanan Selesai 🎉';
        statusDesc = 'Pesanan telah diterima dan transaksi dinyatakan selesai. Terima kasih telah mempercayai Parselin!';
        break;
      case 3:
        bgGradStart = isPickup ? const Color(0xFFC2410C) : const Color(0xFF1D4ED8);
        bgGradEnd = isPickup ? const Color(0xFFFB923C) : const Color(0xFF3B82F6);
        heroIcon = isPickup ? Icons.storefront_rounded : Icons.local_shipping_rounded;
        statusTitle = isPickup ? 'Siap Diambil di Toko 🏬' : 'Dalam Pengiriman Kurir 🚚';
        statusDesc = isPickup
            ? 'Barang pesanan Anda sudah selesai dirangkai dan siap diambil di outlet galeri kami!'
            : 'Paket pesanan sedang dalam perjalanan menuju alamat tujuan Anda.';
        break;
      case 2:
        bgGradStart = const Color(0xFF6B21A8);
        bgGradEnd = const Color(0xFFA855F7);
        heroIcon = Icons.auto_awesome_rounded;
        statusTitle = 'Sedang Dirangkai & Dikerjakan ✂️';
        statusDesc = 'Tim perangkai Parselin sedang menata seserahan / hampers pesanan Anda dengan rapi dan teliti.';
        break;
      case 1:
        bgGradStart = const Color(0xFF92400E);
        bgGradEnd = const Color(0xFFF59E0B);
        heroIcon = Icons.assignment_turned_in_rounded;
        statusTitle = 'Pesanan Diterima Toko 📥';
        statusDesc = 'Admin galeri telah mengonfirmasi pesanan Anda dan menjadwalkan ke meja pengerjaan.';
        break;
      default:
        bgGradStart = const Color(0xFF0F766E);
        bgGradEnd = const Color(0xFF14B8A6);
        heroIcon = Icons.check_circle_rounded;
        statusTitle = 'Pembayaran Berhasil Dilunasi ✅';
        statusDesc = 'Pembayaran telah diverifikasi lunas. Menunggu konfirmasi antrean toko.';
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [bgGradStart, bgGradEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: bgGradEnd.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.fiber_manual_record, color: Colors.white, size: 10),
                    SizedBox(width: 5),
                    Text(
                      'STATUS LIVE TRACKING',
                      style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                    ),
                  ],
                ),
              ),
              Icon(heroIcon, color: Colors.white.withOpacity(0.9), size: 28),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            statusTitle,
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            statusDesc,
            style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.access_time_filled, color: Colors.white, size: 13),
                const SizedBox(width: 6),
                Text(
                  'Update terakhir: ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')} WIB',
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminLiveNoteBanner(String note) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A)),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.campaign_rounded, color: Color(0xFFD97706), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Info Langsung dari Galeri Parselin:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                ),
                const SizedBox(height: 4),
                Text(
                  note,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF78350F), height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisualTimelineStepper(int currentStep, bool isPickup, AppOrder order) {
    final steps = [
      {
        'title': 'Pembayaran Berhasil',
        'desc': 'Lunas (${order.paymentMethod})',
        'icon': Icons.payment_rounded,
      },
      {
        'title': 'Pesanan Diterima Galeri',
        'desc': 'Admin toko telah memverifikasi pesanan Anda',
        'icon': Icons.fact_check_rounded,
      },
      {
        'title': 'Sedang Dirangkai & Dikerjakan',
        'desc': 'Tim pengrajin merangkai seserahan dan hampers',
        'icon': Icons.palette_rounded,
      },
      {
        'title': isPickup ? 'Siap Diambil di Toko' : 'Dalam Pengiriman Kurir',
        'desc': isPickup
            ? 'Barang siap diambil di ${order.pickupStore ?? 'Galeri Kemang'}'
            : 'Kurir sedang membawa paket menuju alamat Anda',
        'icon': isPickup ? Icons.storefront_rounded : Icons.local_shipping_rounded,
      },
      {
        'title': 'Pesanan Selesai',
        'desc': 'Barang pesanan telah diterima dengan baik',
        'icon': Icons.check_circle_rounded,
      },
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0DCEE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.timeline_rounded, color: darkPink, size: 20),
              SizedBox(width: 8),
              Text(
                'Tahapan Pengerjaan Pesanan',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...List.generate(steps.length, (idx) {
            final isDone = idx <= currentStep;
            final isCurrent = idx == currentStep;
            final isLast = idx == steps.length - 1;

            Color nodeColor;
            if (isCurrent) {
              nodeColor = isDone ? darkPink : Colors.orange;
            } else if (isDone) {
              nodeColor = Colors.green;
            } else {
              nodeColor = Colors.grey.shade300;
            }

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Indicator node + vertical line
                  Column(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? darkPink
                              : (isDone ? Colors.green : Colors.grey.shade100),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: nodeColor,
                            width: isCurrent ? 3 : 1.5,
                          ),
                          boxShadow: isCurrent
                              ? [
                                  BoxShadow(
                                    color: darkPink.withOpacity(0.3),
                                    blurRadius: 8,
                                    spreadRadius: 2,
                                  ),
                                ]
                              : null,
                        ),
                        child: Center(
                          child: Icon(
                            isDone ? Icons.check : steps[idx]['icon'] as IconData,
                            color: isDone ? Colors.white : Colors.grey,
                            size: 14,
                          ),
                        ),
                      ),
                      if (!isLast)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: idx < currentStep ? Colors.green : Colors.grey.shade200,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  // Content
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                steps[idx]['title'] as String,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                                  color: isCurrent
                                      ? darkPink
                                      : (isDone ? const Color(0xFF2E1C2B) : Colors.grey),
                                ),
                              ),
                              if (isCurrent) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: darkPink.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'PROSES SAAT INI',
                                    style: TextStyle(
                                      fontSize: 8,
                                      fontWeight: FontWeight.bold,
                                      color: darkPink,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            steps[idx]['desc'] as String,
                            style: TextStyle(
                              fontSize: 11,
                              color: isCurrent ? Colors.black87 : Colors.grey,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildDeliveryDetailsCard(AppOrder order, bool isPickup) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0DCEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPickup ? Icons.storefront_rounded : Icons.local_shipping_rounded,
                color: darkPink,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                isPickup ? 'Rincian Pengambilan di Galeri (Pick Up)' : 'Rincian Alamat Pengiriman (Delivery)',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 20),
          _infoDetailRow('Metode', isPickup ? '🏬 Ambil Sendiri di Toko' : '🚚 Antar ke Alamat (${order.deliveryMethod})'),
          const SizedBox(height: 6),
          _infoDetailRow('Nama Pemesan', order.customerName),
          const SizedBox(height: 6),
          _infoDetailRow('No. Handphone', order.customerPhone),
          const SizedBox(height: 6),
          _infoDetailRow(
            isPickup ? 'Outlet Galeri' : 'Alamat Pengiriman',
            order.deliveryAddress,
          ),
          if (isPickup && order.pickupDate != null) ...[
            const SizedBox(height: 6),
            _infoDetailRow('Jadwal Ambil', '${order.pickupDate} (${order.pickupTime ?? "Jam operasional"})'),
          ],
          if (order.notes != null && order.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            _infoDetailRow('Catatan Khusus', order.notes!),
          ],
        ],
      ),
    );
  }

  Widget _buildItemsBreakdownCard(AppOrder order) {
    final subtotalVal = order.totalPrice - order.shippingCost;
    final subtotalFormatted = 'Rp ${subtotalVal.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
    final shippingFormatted = order.shippingCost == 0 || order.deliveryType.toLowerCase().contains('pickup')
        ? 'Gratis (Rp 0)'
        : 'Rp ${order.shippingCost.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
    final grandFormatted = 'Rp ${order.totalPrice.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0DCEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Daftar Barang (${order.items.length})',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'PEMBAYARAN LUNAS',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.green),
                ),
              ),
            ],
          ),
          const Divider(height: 18),
          ...order.items.map((item) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCF5FA),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.card_giftcard, color: darkPink, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${item.quantity} pcs × ${item.price ?? "Rp 0"}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          const Divider(height: 18),
          _infoDetailRow('Subtotal Belanja', subtotalFormatted),
          const SizedBox(height: 4),
          _infoDetailRow('Ongkos Kirim', shippingFormatted),
          const Divider(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total Pembayaran', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text(
                grandFormatted,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: darkPink),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoDetailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ),
        const Text(': ', style: TextStyle(fontSize: 11, color: Colors.grey)),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  Widget _contactInfoTile(IconData icon, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: darkPink),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCustomerCompletionCard(AppOrder order) {
    final isPickup = order.deliveryType.toLowerCase().contains('pickup');
    final isReadyOrDelivered = order.status == 'Siap Diambil' || order.status == 'Dikirim';
    final isFinished = order.status == 'Selesai';

    if (isFinished) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF86EFAC)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: Color(0xFFDCFCE7),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.verified_rounded, color: Color(0xFF16A34A), size: 28),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pesanan Telah Selesai 🎉',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF14532D)),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Anda telah mengonfirmasi bahwa paket pesanan sudah diterima dengan lengkap dan baik.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF166534), height: 1.3),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (isReadyOrDelivered) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF22C55E), width: 1.8),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF22C55E).withOpacity(0.12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.mark_email_read_rounded, color: Color(0xFF15803D), size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isPickup ? 'Paket Sudah Anda Ambil di Galeri?' : 'Paket Sudah Sampai & Anda Terima?',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF14532D)),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Mohon periksa kelengkapan pesanan sebelum menekan tombol penyelesaian di bawah.',
                        style: TextStyle(fontSize: 11, color: Color(0xFF166534)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  foregroundColor: Colors.white,
                  elevation: 2,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => _confirmOrderReceived(order),
                icon: const Icon(Icons.check_circle_rounded, size: 20),
                label: const Text(
                  'Konfirmasi Paket Diterima (Selesaikan)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF0DCEE)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: darkPink.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.hourglass_bottom_rounded, color: darkPink, size: 20),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tahap Pengerjaan oleh Toko',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                SizedBox(height: 2),
                Text(
                  'Tombol konfirmasi penerimaan akan aktif saat paket siap diambil di galeri atau sedang dikirim kurir.',
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _confirmOrderReceived(AppOrder order) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Row(
          children: [
            Icon(Icons.verified_rounded, color: Colors.green, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Konfirmasi Pesanan Selesai',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Apakah Anda sudah menerima seluruh pesanan dalam kondisi lengkap, rapi, dan baik?',
              style: TextStyle(fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('No. Pesanan: ${order.orderNumber}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('Penerima: ${order.customerName}', style: const TextStyle(fontSize: 11, color: Colors.black87)),
                  const SizedBox(height: 2),
                  Text(
                    'Total: Rp ${order.totalPrice.toStringAsFixed(0).replaceAllMapped(RegExp(r"(\d{1,3})(?=(\d{3})+(?!\d))"), (m) => "${m[1]}.")}',
                    style: const TextStyle(fontSize: 11, color: darkPink, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Belum', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await AdminRepository.updateOrderStatus(
                order.id,
                'Selesai',
                adminNote: 'Pesanan telah diterima dan diselesaikan oleh pelanggan.',
              );
              if (mounted) {
                _showRatingAndFeedbackSheet(order);
              }
            },
            child: const Text('Ya, Sudah Diterima', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showRatingAndFeedbackSheet(AppOrder order) {
    int currentRating = 5;
    final reviewController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setRatingState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: const Column(
              children: [
                Icon(Icons.stars_rounded, color: Color(0xFFE9A52E), size: 48),
                SizedBox(height: 8),
                Text(
                  'Pesanan Selesai!',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 4),
                Text(
                  'Bagikan pengalaman Anda berbelanja seserahan di Parselin',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RatingStars(
                    rating: currentRating,
                    onChanged: (newVal) => setRatingState(() => currentRating = newVal),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: reviewController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: 'Tulis ulasan Anda (contoh: Rangkaian seserahannya sangat cantik & rapi!)...',
                      hintStyle: const TextStyle(fontSize: 11, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Nanti Saja', style: TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: darkPink,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Terima kasih banyak atas ulasan Anda!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
                child: const Text('Kirim Ulasan', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }
}

// PROFIL

// ─── HELPER GANTI PASSWORD SUPABASE & AUTO-HEAL JWT METADATA ─────────────────

String _getLocalCachedAvatar(String userId) {
  if (userId.isEmpty) return '';
  try {
    return html.window.localStorage['parselin_avatar_$userId'] ?? '';
  } catch (_) {
    return '';
  }
}

void _setLocalCachedAvatar(String userId, String avatarData) {
  if (userId.isEmpty) return;
  try {
    if (avatarData.isEmpty) {
      html.window.localStorage.remove('parselin_avatar_$userId');
    } else {
      html.window.localStorage['parselin_avatar_$userId'] = avatarData;
    }
  } catch (_) {}
}

/// Jika user_metadata berisi Base64 foto besar (>512 byte), pindahkan ke cache/profiles
/// dan bersihkan dari auth.users via Admin API agar header JWT tidak ditolak Cloudflare (Failed to fetch).
Future<void> _healBloatedUserMetadataIfNeeded(User user) async {
  final rawMetaAvatar = _safeString(user.userMetadata?['avatar_url']);
  if (rawMetaAvatar.length <= 512) return;

  _setLocalCachedAvatar(user.id, rawMetaAvatar);
  DemoAccount.avatarUrl = rawMetaAvatar;

  try {
    await supabase.from('profiles').upsert({
      'id': user.id,
      'avatar_url': rawMetaAvatar,
    });
  } catch (_) {}

  try {
    final cleanMeta = Map<String, dynamic>.from(user.userMetadata ?? {});
    cleanMeta['avatar_url'] = '';
    final resp = await http.put(
      Uri.parse('$_supabaseUrl/auth/v1/admin/users/${user.id}'),
      headers: {
        'Authorization': 'Bearer $_serviceRoleKey',
        'apikey': _serviceRoleKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'user_metadata': cleanMeta}),
    );
    if (resp.statusCode == 200) {
      try {
        await supabase.auth.refreshSession();
      } catch (_) {}
    }
  } catch (e) {
    debugPrint('Auto-heal metadata info: $e');
  }
}

/// Mengubah password langsung ke Supabase Auth (`auth.users`) dan memverifikasi
/// dengan login ulang otomatis menggunakan password baru agar 100% tersimpan & sesi bersih.
Future<void> _changeUserPasswordVerified({
  required User user,
  required String newPass,
}) async {
  // 1. Pastikan JWT tidak penuh karena foto Base64 di user_metadata
  await _healBloatedUserMetadataIfNeeded(user);

  bool updatedInSupabase = false;
  String? lastError;

  // 2. Jalur Utama: Update langsung ke Supabase Auth Admin API (pasti menembus auth.users
  //    meskipun sesi/token lama kadaluarsa atau header sebelumnya terlalu besar)
  try {
    final adminResp = await http.put(
      Uri.parse('$_supabaseUrl/auth/v1/admin/users/${user.id}'),
      headers: {
        'Authorization': 'Bearer $_serviceRoleKey',
        'apikey': _serviceRoleKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'password': newPass}),
    );

    if (adminResp.statusCode == 200) {
      updatedInSupabase = true;
    } else {
      lastError = 'Admin Auth (${adminResp.statusCode}): ${adminResp.body}';
    }
  } catch (e) {
    lastError = e.toString();
  }

  // 3. Jalur Pendamping: supabase.auth.updateUser jika Admin API tidak terpakai
  if (!updatedInSupabase) {
    try {
      final res = await supabase.auth.updateUser(UserAttributes(password: newPass));
      if (res.user != null) {
        updatedInSupabase = true;
      }
    } catch (e) {
      lastError = e.toString();
    }
  }

  if (!updatedInSupabase) {
    throw Exception(lastError ?? 'Tidak dapat menghubungi server Supabase Auth');
  }

  // 4. Verifikasi langsung ke Supabase dengan signInWithPassword menggunakan password baru.
  //    Langkah ini memastikan password benar-benar sudah berubah di database Supabase
  //    sekaligus memperbarui token sesi aktif pengguna.
  final email = _safeString(user.email);
  if (email.isNotEmpty) {
    final signInRes = await supabase.auth.signInWithPassword(
      email: email,
      password: newPass,
    );
    if (signInRes.user == null) {
      throw Exception('Verifikasi login dengan password baru gagal.');
    }
  }

  DemoAccount.password = newPass;
}

void _showVerifiedChangePasswordDialog(
  BuildContext hostContext, {
  VoidCallback? onRequireLogin,
}) {
  final user = supabase.auth.currentUser;
  if (user == null) {
    ScaffoldMessenger.of(hostContext).showSnackBar(
      const SnackBar(
        content: Text('Silakan login terlebih dahulu untuk mengubah password'),
        backgroundColor: darkPink,
      ),
    );
    Navigator.push(
      hostContext,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    ).then((_) => onRequireLogin?.call());
    return;
  }

  final newPassCtrl = TextEditingController();
  final confirmPassCtrl = TextEditingController();
  bool showPass1 = false;
  bool showPass2 = false;
  bool isSaving = false;

  showDialog(
    context: hostContext,
    builder: (ctx) => StatefulBuilder(
      builder: (dlgContext, setDlgState) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Row(
          children: [
            Icon(Icons.lock_reset, color: darkPink, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Ganti Password Baru',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Akun: ${user.email ?? "-"}',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: primaryPurple),
              ),
              const SizedBox(height: 4),
              const Text(
                'Masukkan password baru minimal 6 karakter.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              const Text(
                'Password Baru',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF555555)),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: newPassCtrl,
                obscureText: !showPass1,
                decoration: InputDecoration(
                  hintText: 'Minimal 6 karakter',
                  prefixIcon: const Icon(Icons.key_outlined, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(showPass1 ? Icons.visibility_off : Icons.visibility, size: 18),
                    onPressed: () => setDlgState(() => showPass1 = !showPass1),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: pink, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Konfirmasi Password Baru',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF555555)),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: confirmPassCtrl,
                obscureText: !showPass2,
                decoration: InputDecoration(
                  hintText: 'Ulangi password baru',
                  prefixIcon: const Icon(Icons.check_circle_outline, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(showPass2 ? Icons.visibility_off : Icons.visibility, size: 18),
                    onPressed: () => setDlgState(() => showPass2 = !showPass2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: pink, width: 1.5),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: isSaving ? null : () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: darkPink,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: isSaving
                ? null
                : () async {
                    final newPass = newPassCtrl.text.trim();
                    final confirmPass = confirmPassCtrl.text.trim();

                    if (newPass.isEmpty || confirmPass.isEmpty) {
                      ScaffoldMessenger.of(hostContext).showSnackBar(
                        const SnackBar(content: Text('Semua kolom password harus diisi')),
                      );
                      return;
                    }

                    if (newPass.length < 6) {
                      ScaffoldMessenger.of(hostContext).showSnackBar(
                        const SnackBar(content: Text('Password minimal 6 karakter')),
                      );
                      return;
                    }

                    if (newPass != confirmPass) {
                      ScaffoldMessenger.of(hostContext).showSnackBar(
                        const SnackBar(content: Text('Password baru dan konfirmasi tidak cocok')),
                      );
                      return;
                    }

                    setDlgState(() => isSaving = true);

                    try {
                      await _changeUserPasswordVerified(
                        user: user,
                        newPass: newPass,
                      );

                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                      }
                      if (hostContext.mounted) {
                        ScaffoldMessenger.of(hostContext).showSnackBar(
                          const SnackBar(
                            content: Text('Password berhasil dirubah'),
                            backgroundColor: Colors.green,
                            duration: Duration(seconds: 3),
                          ),
                        );
                      }
                    } catch (e) {
                      if (dlgContext.mounted) {
                        setDlgState(() => isSaving = false);
                      }
                      if (hostContext.mounted) {
                        ScaffoldMessenger.of(hostContext).showSnackBar(
                          SnackBar(
                            content: Text('Gagal mengganti password: $e'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
            child: isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
}

// PROFIL

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _displayName = 'Pengguna';
  String _displayEmail = '-';
  String _displayPhone = '-';
  String _avatarUrl = '';
  bool _isLoading = true;

  bool get _hasAvatar => _safeString(_avatarUrl).isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    final user = supabase.auth.currentUser;
    String name = _safeString(user?.userMetadata?['full_name']);
    if (name.isEmpty && user == null) name = _safeString(DemoAccount.name);

    String phone = _safeString(user?.userMetadata?['phone']);
    if (phone.isEmpty && user == null) phone = _safeString(DemoAccount.phone);

    String avatar = _safeString(user?.userMetadata?['avatar_url']);
    if (avatar.isEmpty && user != null) {
      avatar = _getLocalCachedAvatar(user.id);
    }
    if (avatar.isEmpty && user == null) avatar = _safeString(DemoAccount.avatarUrl);

    String email = _safeString(user?.email);
    if (email.isEmpty && user == null) email = _safeString(DemoAccount.email);
    if (email.isEmpty) email = '-';

    if (user != null) {
      // Pastikan DemoAccount tidak menyimpan sisa akun sebelumnya
      if (_safeString(DemoAccount.email).isNotEmpty &&
          _safeString(DemoAccount.email).toLowerCase() != _safeString(user.email).toLowerCase()) {
        DemoAccount.clear();
      }

      // Auto-heal jika user_metadata terlanjur menyimpan foto Base64 besar
      if (_safeString(user.userMetadata?['avatar_url']).length > 512) {
        unawaited(_healBloatedUserMetadataIfNeeded(user));
      }
      try {
        final profileData = await supabase
            .from('profiles')
            .select('full_name, phone, avatar_url')
            .eq('id', user.id)
            .maybeSingle();
        if (profileData != null) {
          final pName = _safeString(profileData['full_name']);
          final pPhone = _safeString(profileData['phone']);
          final pAvatar = _safeString(profileData['avatar_url']);
          if (pName.isNotEmpty) name = pName;
          if (pPhone.isNotEmpty) phone = pPhone;
          if (pAvatar.isNotEmpty) {
            avatar = pAvatar;
            _setLocalCachedAvatar(user.id, pAvatar);
          }
        }
      } catch (e) {
        debugPrint('Error loading profile: $e');
      }

      DemoAccount.email = user.email;
      DemoAccount.name = name;
      DemoAccount.phone = phone;
      DemoAccount.avatarUrl = avatar;
    }

    if (name.isEmpty) name = 'Pengguna';
    if (phone.isEmpty) phone = '-';

    if (mounted) {
      setState(() {
        _displayName = name;
        _displayEmail = email;
        _displayPhone = phone;
        _avatarUrl = avatar;
        _isLoading = false;
      });
    }
  }

  void _pickProfileImage({Function(String)? onPicked}) {
    try {
      final uploadInput = html.FileUploadInputElement()..accept = 'image/*';
      uploadInput.click();

      uploadInput.onChange.listen((e) {
        final files = uploadInput.files;
        if (files != null && (files.length ?? 0) > 0) {
          final file = files[0];
          final reader = html.FileReader();

          reader.onLoadEnd.listen((e) {
            final res = reader.result;
            if (res != null && mounted) {
              final newUrl = _safeString(res);
              if (newUrl.isNotEmpty) {
                if (onPicked != null) {
                  onPicked(newUrl);
                } else {
                  _saveNewAvatar(newUrl);
                }
              }
            }
          });

          reader.readAsDataUrl(file);
        }
      });
    } catch (e) {
      debugPrint('Error picking profile image: $e');
    }
  }

  Future<void> _saveNewAvatar(String newUrl) async {
    final cleanUrl = _safeString(newUrl);
    final user = supabase.auth.currentUser;
    setState(() {
      _avatarUrl = cleanUrl;
    });
    DemoAccount.avatarUrl = cleanUrl;

    if (user != null) {
      _setLocalCachedAvatar(user.id, cleanUrl);
      try {
        // Jangan simpan string Base64 besar (>512 char) di user_metadata agar JWT tetap kecil & cepat
        final safeJwtAvatar = cleanUrl.length <= 512 ? cleanUrl : '';
        await _healBloatedUserMetadataIfNeeded(user);
        try {
          await supabase.auth.updateUser(
            UserAttributes(
              data: {'avatar_url': safeJwtAvatar},
            ),
          );
        } catch (_) {}
        try {
          await supabase.from('profiles').upsert({
            'id': user.id,
            'avatar_url': cleanUrl,
          });
        } catch (_) {}
      } catch (e) {
        debugPrint('Error saving avatar: $e');
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(cleanUrl.isNotEmpty ? '✅ Foto profil berhasil diubah!' : 'Foto profil telah dihapus'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showChangeAvatarSheet() {
    final user = supabase.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan login terlebih dahulu untuk mengubah foto profil'),
          backgroundColor: darkPink,
        ),
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      ).then((_) => _loadProfileData());
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Ganti Foto Profil',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: darkPink.withOpacity(0.3), width: 2),
                  ),
                  child: _buildAvatarWidget(_avatarUrl, size: 80),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: darkPink,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _pickProfileImage();
                  },
                  icon: const Icon(Icons.file_upload_outlined, size: 20),
                  label: const Text('Pilih Foto Baru (Choose File)', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              if (_hasAvatar) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Colors.redAccent),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _saveNewAvatar('');
                    },
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Hapus Foto Profil'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showEditProfileDialog() {
    final user = supabase.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan login terlebih dahulu untuk mengubah profil'),
          backgroundColor: darkPink,
        ),
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      ).then((_) => _loadProfileData());
      return;
    }

    final nameController = TextEditingController(text: _displayName == 'Pengguna' ? '' : _displayName);
    final phoneController = TextEditingController(text: _displayPhone == '-' ? '' : _displayPhone);
    String tempAvatar = _avatarUrl;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: const Row(
            children: [
              Icon(Icons.edit_note, color: darkPink, size: 24),
              SizedBox(width: 8),
              Text(
                'Edit Profil',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar preview & ganti foto button
                Center(
                  child: Column(
                    children: [
                      Stack(
                        children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: darkPink.withOpacity(0.3), width: 2),
                            ),
                            child: _buildAvatarWidget(tempAvatar, size: 76),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: GestureDetector(
                              onTap: () {
                                _pickProfileImage(onPicked: (pickedUrl) {
                                  setDlgState(() {
                                    tempAvatar = _safeString(pickedUrl);
                                  });
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: darkPink,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.camera_alt,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: darkPink,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () {
                          _pickProfileImage(onPicked: (pickedUrl) {
                            setDlgState(() {
                              tempAvatar = _safeString(pickedUrl);
                            });
                          });
                        },
                        icon: const Icon(Icons.file_upload_outlined, size: 15),
                        label: const Text('Ganti Foto', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Nama Lengkap',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF555555)),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    hintText: 'Masukkan nama lengkap',
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: pink, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Nomor Telepon',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF555555)),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: 'Contoh: 08123456789',
                    prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: pink, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Email: $_displayEmail (tidak dapat diubah)',
                  style: const TextStyle(fontSize: 10, color: Colors.grey, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: darkPink,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      final newName = nameController.text.trim();
                      final newPhone = phoneController.text.trim();

                      if (newName.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Nama lengkap tidak boleh kosong')),
                        );
                        return;
                      }

                      setDlgState(() => isSaving = true);

                      try {
                        _setLocalCachedAvatar(user.id, tempAvatar);
                        await _healBloatedUserMetadataIfNeeded(user);
                        final safeJwtAvatar = tempAvatar.length <= 512 ? tempAvatar : '';

                        // 1. Update Supabase Auth user metadata (tanpa Base64 besar agar JWT aman)
                        try {
                          await supabase.auth.updateUser(
                            UserAttributes(
                              data: {
                                'full_name': newName,
                                'phone': newPhone,
                                'avatar_url': safeJwtAvatar,
                              },
                            ),
                          );
                        } catch (_) {
                          // Fallback via Admin API jika token sesi sedang disegarkan
                          final cleanMeta = Map<String, dynamic>.from(user.userMetadata ?? {});
                          cleanMeta['full_name'] = newName;
                          cleanMeta['phone'] = newPhone;
                          cleanMeta['avatar_url'] = safeJwtAvatar;
                          await http.put(
                            Uri.parse('$_supabaseUrl/auth/v1/admin/users/${user.id}'),
                            headers: {
                              'Authorization': 'Bearer $_serviceRoleKey',
                              'apikey': _serviceRoleKey,
                              'Content-Type': 'application/json',
                            },
                            body: jsonEncode({'user_metadata': cleanMeta}),
                          );
                        }

                        // 2. Update Supabase profiles table
                        try {
                          await supabase.from('profiles').upsert({
                            'id': user.id,
                            'full_name': newName,
                            'phone': newPhone,
                            'avatar_url': tempAvatar,
                          });
                        } catch (_) {}

                        // 3. Update DemoAccount
                        DemoAccount.name = newName;
                        DemoAccount.phone = newPhone;
                        DemoAccount.avatarUrl = tempAvatar;

                        if (mounted) {
                          setState(() {
                            _displayName = newName;
                            if (newPhone.isNotEmpty) _displayPhone = newPhone;
                            _avatarUrl = tempAvatar;
                          });
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('✅ Profil berhasil diperbarui!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Gagal memperbarui profil: $e')),
                          );
                        }
                      } finally {
                        setDlgState(() => isSaving = false);
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    _showVerifiedChangePasswordDialog(
      context,
      onRequireLogin: _loadProfileData,
    );
  }

  Widget _buildAvatarWidget(dynamic url, {double size = 72}) {
    final cleanUrl = _safeString(url);
    if (cleanUrl.isNotEmpty) {
      return ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: _buildUniversalImage(cleanUrl, width: size, height: size, fit: BoxFit.cover),
        ),
      );
    }
    return Icon(
      Icons.person,
      size: size * 0.65,
      color: const Color(0xFF929292),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: const MaterialScrollBehavior().copyWith(overscroll: false),
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(1, 0, 1, 20),
        child: Column(
          children: [
            // Header Profile
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFFFE6EF), Color(0xFFFFEDFB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(30),
                ),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Aset cuaca 3D menempel rata kiri atas
                  Positioned(
                    left: 0,
                    top: math.max(MediaQuery.viewPaddingOf(context).top, 10.0) + 6,
                    child: const WeatherIcon(size: 56),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      math.max(MediaQuery.viewPaddingOf(context).top, 10.0) + 16,
                      20,
                      22,
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 12),
                        // Avatar dengan tombol kamera
                        GestureDetector(
                          onTap: _showChangeAvatarSheet,
                          child: Stack(
                            children: [
                              Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 3),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.08),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: _buildAvatarWidget(_avatarUrl, size: 76),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: darkPink,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _displayName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            InkWell(
                              onTap: _showEditProfileDialog,
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.85),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: pink.withOpacity(0.4)),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.edit_outlined, size: 14, color: darkPink),
                                    SizedBox(width: 4),
                                    Text(
                                      'Edit Profil',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: darkPink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: _showChangeAvatarSheet,
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.85),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: pink.withOpacity(0.4)),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.photo_camera_outlined, size: 14, color: darkPink),
                                    SizedBox(width: 4),
                                    Text(
                                      'Ganti Foto',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: darkPink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Private Information
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
              color: const Color(0xFFFFFAFC),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Informasi Akun',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      TextButton.icon(
                        onPressed: _showEditProfileDialog,
                        icon: const Icon(Icons.edit, size: 14, color: darkPink),
                        label: const Text(
                          'Edit',
                          style: TextStyle(fontSize: 12, color: darkPink, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.fromLTRB(15, 15, 15, 20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(21),
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFCE9FC), Color(0xFFFFE9ED)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ProfileField(
                          label: 'Nama',
                          value: _displayName,
                          icon: Icons.account_circle_outlined,
                          trailing: IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18, color: darkPink),
                            tooltip: 'Ubah Nama',
                            onPressed: _showEditProfileDialog,
                          ),
                        ),
                        const SizedBox(height: 13),
                        ProfileField(
                          label: 'Email',
                          value: _displayEmail,
                          icon: Icons.mail_outline,
                        ),
                        const SizedBox(height: 13),
                        ProfileField(
                          label: 'Nomor Telepon',
                          value: _displayPhone,
                          icon: Icons.phone_outlined,
                          trailing: IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18, color: darkPink),
                            tooltip: 'Ubah Nomor Telepon',
                            onPressed: _showEditProfileDialog,
                          ),
                        ),
                        const SizedBox(height: 13),
                        ProfileField(
                          label: 'Password',
                          value: '••••••••',
                          icon: Icons.key_outlined,
                          trailing: TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: darkPink,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            ),
                            icon: const Icon(Icons.lock_reset, size: 16),
                            label: const Text(
                              'Ganti Password',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                            onPressed: _showChangePasswordDialog,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Tombol Panel Admin (jika admin)
            if ((supabase.auth.currentUser?.userMetadata?['role']?.toString() == 'admin') ||
                (supabase.auth.currentUser?.appMetadata != null &&
                    supabase.auth.currentUser?.appMetadata['role']?.toString() == 'admin') ||
                supabase.auth.currentUser?.email == 'admin@parselin.com')
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF884271),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AdminMainScreen()),
                      );
                    },
                    icon: const Icon(Icons.admin_panel_settings, size: 20),
                    label: const Text('Buka Panel Admin Gudang'),
                  ),
                ),
              ),

            // Tombol Logout
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await supabase.auth.signOut();
                    DemoAccount.clear();
                    if (context.mounted) {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const MainScreen()),
                        (route) => false,
                      );
                    }
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Log out'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileField extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Widget? trailing;
  final VoidCallback? onTap;

  const ProfileField({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 10, bottom: 8),
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF666666)),
          ),
        ),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(17),
          child: Container(
            width: double.infinity,
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(17),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(icon, size: 22, color: darkPink),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// KATALOG KERANJANG

class CartPage extends StatefulWidget {
  final List<CartItem> items;
  final String initialCategory;
  final ValueChanged<String>? onCategoryChanged;
  final ValueChanged<String> onIncrease;
  final ValueChanged<String> onDecrease;
  final ValueChanged<String>? onRemove;
  final void Function(CartItem item, int quantity)? onAddPackage;
  final VoidCallback? onOrderSuccess;
  final bool isBarangCatalog;

  const CartPage({
    super.key,
    required this.items,
    this.initialCategory = 'Semua',
    this.onCategoryChanged,
    required this.onIncrease,
    required this.onDecrease,
    this.onRemove,
    this.onAddPackage,
    this.onOrderSuccess,
    this.isBarangCatalog = false,
  });

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  static const List<Map<String, String>> _barangCategories = [
    {'name': 'Bodycare'},
    {'name': 'Perhiasan'},
    {'name': 'Alat Sholat'},
    {'name': 'Fashion & Kain'},
    {'name': 'Bunga Segar'},
  ];

  static const List<CartItem> _barangProducts = [
    // Bodycare
    CartItem(name: 'COSRX Snail Mucin Essence', price: 'Rp 185.000', imageAsset: 'assets/katalog_barang/bodycare/Cosrx.png', category: 'Bodycare'),
    CartItem(name: 'Moisturizer Skintific', price: 'Rp 95.000', imageAsset: 'assets/katalog_barang/bodycare/Moisturizer Skintific.png', category: 'Bodycare'),
    CartItem(name: 'Biore Face Wash', price: 'Rp 40.000', imageAsset: 'assets/katalog_barang/bodycare/Biore Face Wash.png', category: 'Bodycare'),
    CartItem(name: 'Lotion Hada Labo', price: 'Rp 70.000', imageAsset: 'assets/katalog_barang/bodycare/Lotion Hada Labo.png', category: 'Bodycare'),
    CartItem(name: 'Lotion Vaseline Aloe Vera', price: 'Rp 50.000', imageAsset: 'assets/katalog_barang/bodycare/Lotion Vaseline Aloe Vera.png', category: 'Bodycare'),
    CartItem(name: 'Moisturizer Nivea', price: 'Rp 35.000', imageAsset: 'assets/katalog_barang/bodycare/Moisturizer Nivea.png', category: 'Bodycare'),
    CartItem(name: 'Serum Ordinary', price: 'Rp 130.000', imageAsset: 'assets/katalog_barang/bodycare/Serum Odinary.png', category: 'Bodycare'),
    CartItem(name: 'Lotion Cerave', price: 'Rp 230.000', imageAsset: 'assets/katalog_barang/bodycare/Lotion Cerave.png', category: 'Bodycare'),
    // Perhiasan
    CartItem(name: 'Kalung Berlian Susun Tiga', price: 'Rp 355.000', imageAsset: 'assets/katalog_barang/perhiasan/Kalung Berlian Susun Tiga.png', category: 'Perhiasan'),
    CartItem(name: 'Cincin Safir Biru', price: 'Rp 220.000', imageAsset: 'assets/katalog_barang/perhiasan/Cincin Safir Biru.png', category: 'Perhiasan'),
    CartItem(name: 'Gelang Mutiara Bunga', price: 'Rp 275.000', imageAsset: 'assets/katalog_barang/perhiasan/Gelang Mutiara Bunga.png', category: 'Perhiasan'),
    CartItem(name: 'Anting Rubi Menjunta', price: 'Rp 195.000', imageAsset: 'assets/katalog_barang/perhiasan/Anting Rubi Menjunta.png', category: 'Perhiasan'),
    CartItem(name: 'Set Gelang & Anting Zamrud', price: 'Rp 565.000', imageAsset: 'assets/katalog_barang/perhiasan/Set Gelang dan Anting Daun Zamrud.png', category: 'Perhiasan'),
    CartItem(name: 'Set Cincin Solitaire & Anting', price: 'Rp 335.000', imageAsset: 'assets/katalog_barang/perhiasan/Set Cincin Solitaire dan Anting.png', category: 'Perhiasan'),
    CartItem(name: 'Set Cincin Diamond', price: 'Rp 400.000', imageAsset: 'assets/katalog_barang/perhiasan/Set Cincin Diamond.png', category: 'Perhiasan'),
    CartItem(name: 'Gelang Emas Ukir Permata', price: 'Rp 380.000', imageAsset: 'assets/katalog_barang/perhiasan/Gelang Emas Ukir Permata.png', category: 'Perhiasan'),
    // Alat Sholat
    CartItem(name: 'Sajadah Gulung', price: 'Rp 135.000', imageAsset: 'assets/katalog_barang/alat_sholat/Sajadah Gulung Rp 135.000.png', category: 'Alat Sholat'),
    CartItem(name: 'Tasbih Mutiara Putih', price: 'Rp 40.000', imageAsset: 'assets/katalog_barang/alat_sholat/Tasbih Mutiara Putih Rp 40.000.png', category: 'Alat Sholat'),
    CartItem(name: 'Gelang Tasbih', price: 'Rp 45.000', imageAsset: 'assets/katalog_barang/alat_sholat/Gelang Tasbih Rp 45.000.png', category: 'Alat Sholat'),
    CartItem(name: 'Sarung Motif Songket', price: 'Rp 70.000', imageAsset: 'assets/katalog_barang/alat_sholat/Sarung Motif Songket Rp 70.000.png', category: 'Alat Sholat'),
    CartItem(name: 'Sajadah Lipat Biru Navy', price: 'Rp 110.000', imageAsset: 'assets/katalog_barang/alat_sholat/Sajadah Lipat Biru Navy Rp 110.000.png', category: 'Alat Sholat'),
    CartItem(name: 'Mukena Putih Renda', price: 'Rp 230.000', imageAsset: 'assets/katalog_barang/alat_sholat/Mukena Putih Renda Rp 230.000.png', category: 'Alat Sholat'),
    CartItem(name: 'Peci Hijau Zamrud', price: 'Rp 70.000', imageAsset: 'assets/katalog_barang/alat_sholat/Peci Hijau Zamrud Rp 70.000.png', category: 'Alat Sholat'),
    CartItem(name: 'Peci Hitam Polos Beludru', price: 'Rp 90.000', imageAsset: 'assets/katalog_barang/alat_sholat/Peci Hitam Polos Beludru Rp 90.000.png', category: 'Alat Sholat'),
    // Fashion & Kain
    CartItem(name: 'Rok Biru Motif Emas', price: 'Rp 180.000', imageAsset: 'assets/katalog_barang/fashion_dan_kain/Rok Biru Motif Emas Rp 180.000.png', category: 'Fashion & Kain'),
    CartItem(name: 'Gaun Biru Motif Emas', price: 'Rp 210.000', imageAsset: 'assets/katalog_barang/fashion_dan_kain/Gaun Biru Motif Emas Rp 210.000.png', category: 'Fashion & Kain'),
    CartItem(name: 'Heels Biru Emas', price: 'Rp 160.000', imageAsset: 'assets/katalog_barang/fashion_dan_kain/Heels Biru Emas Rp 160.000.png', category: 'Fashion & Kain'),
    CartItem(name: 'Kain Batik Cap Cokelat', price: 'Rp 70.000', imageAsset: 'assets/katalog_barang/fashion_dan_kain/Kain Batik Cap Cokelat Rp 70.000.png', category: 'Fashion & Kain'),
    CartItem(name: 'Kain Rok Lilit Batik Krem', price: 'Rp 190.000', imageAsset: 'assets/katalog_barang/fashion_dan_kain/Krem Rp 190.000.png', category: 'Fashion & Kain'),
    CartItem(name: 'Rok Batik Hitam Motif Bunga', price: 'Rp 330.000', imageAsset: 'assets/katalog_barang/fashion_dan_kain/Rok Batik Hitam Motif Bunga Klasik Rp 330.000.png', category: 'Fashion & Kain'),
    CartItem(name: 'Kebaya Modern Putih Brokat', price: 'Rp 300.000', imageAsset: 'assets/katalog_barang/fashion_dan_kain/Krem Brokat Rp 300.000.png', category: 'Fashion & Kain'),
    CartItem(name: 'Selendang Hijau', price: 'Rp 40.000', imageAsset: 'assets/katalog_barang/fashion_dan_kain/Selendang Hijau Rp 40.000.png', category: 'Fashion & Kain'),
    // Bunga Segar
    CartItem(name: 'Buket Mawar Merah Klasik', price: 'Rp 150.000', imageAsset: 'assets/katalog_barang/bunga_segar/Buket Mawar Merah Klasik.png', category: 'Bunga Segar'),
    CartItem(name: 'Buket Bunga Ungu & Lavender', price: 'Rp 370.000', imageAsset: 'assets/katalog_barang/bunga_segar/Buket Bunga Ungu & Lavender.png', category: 'Bunga Segar'),
    CartItem(name: 'Buket Bunga Matahari Cerah', price: 'Rp 110.000', imageAsset: 'assets/katalog_barang/bunga_segar/Buket Bunga Matahari (Sunflower) Cerah.png', category: 'Bunga Segar'),
    CartItem(name: 'Buket Bunga Lily & Mawar Putih', price: 'Rp 70.000', imageAsset: 'assets/katalog_barang/bunga_segar/Buket Bunga Lily & Mawar Putih Rp 70.000.png', category: 'Bunga Segar'),
    CartItem(name: 'Buket Bunga Krisan', price: 'Rp 160.000', imageAsset: 'assets/katalog_barang/bunga_segar/Buket Bunga Krisan Rp 160.000.png', category: 'Bunga Segar'),
    CartItem(name: 'Buket Bunga Tulip Warna-Warni', price: 'Rp 130.000', imageAsset: 'assets/katalog_barang/bunga_segar/Buket Bunga Tulip Warna-Warni Rp 130.000.png', category: 'Bunga Segar'),
    CartItem(name: 'Buket Bunga Hortensia Biru', price: 'Rp 135.000', imageAsset: 'assets/katalog_barang/bunga_segar/Gemini_Generated_Image_3wf92p3wf92p3wf9 1.png', category: 'Bunga Segar'),
    CartItem(name: 'Buket Mawar Pink Lembut', price: 'Rp 90.000', imageAsset: 'assets/katalog_barang/bunga_segar/Buket Mawar Pink Lembut Rp 90.000.png', category: 'Bunga Segar'),
  ];

  static const List<CartItem> _products = [
    // ── 1. SESERAHAN (Isi Sebelumnya + Tambahan Lengkap) ────────────────────
    CartItem(
      name: 'Seserahan Alat Sholat',
      price: 'Rp 230.000',
      imageAsset: 'assets/katalog/seserahan/Seseraham_kain.png',
      category: 'Seserahan',
      description: 'Set seserahan alat sholat elegan siap hantaran',
    ),
    CartItem(
      name: 'Seserahan Sepatu dan Tas',
      price: 'Rp 370.000',
      imageAsset: 'assets/katalog/seserahan/Seserahan_alat_mandi.png',
      category: 'Seserahan',
      description: 'Hantaran eksklusif sepatu dan tas pesta',
    ),
    CartItem(
      name: 'Seserahan Pernikahan Aesthetic',
      price: 'Rp 150.000',
      imageAsset: 'assets/katalog/seserahan/Seserahan_alat_sholat.png',
      category: 'Seserahan',
      description: 'Rangkaian seserahan pernikahan tema aesthetic modern',
    ),
    CartItem(
      name: 'Paket Perlengkapan Sholat',
      price: 'Rp 320.000',
      imageAsset: 'assets/katalog/seserahan/Seserahan_alat_sholat2.png',
      category: 'Seserahan',
      description: 'Mukena, sajadah, Al-Qur\'an, dan tasbih',
    ),
    CartItem(
      name: 'Paket Skincare dan Makeup',
      price: 'Rp 450.000',
      imageAsset: 'assets/katalog/seserahan/Seserahan_makanan.png',
      category: 'Seserahan',
      description: 'Rangkaian skincare wajah & perlengkapan makeup pilihan',
    ),
    CartItem(
      name: 'Paket Tas, Sepatu & Sandal',
      price: 'Rp 580.000',
      imageAsset: 'assets/katalog/seserahan/Seserahan_sepatu.png',
      category: 'Seserahan',
      description: 'Paket lengkap tas, sepatu pesta, dan sandal cantik',
    ),
    CartItem(
      name: 'Paket Pakaian dan Lingerie',
      price: 'Rp 490.000',
      imageAsset: 'assets/katalog/seserahan/Seserahan_skincare.png',
      category: 'Seserahan',
      description: 'Set pakaian formal, busana harian, dan lingerie elegan',
    ),
    CartItem(
      name: 'Paket Perlengkapan Mandi & Tubuh',
      price: 'Rp 285.000',
      imageAsset: 'assets/katalog/seserahan/Sesesrahan_kalung.png',
      category: 'Seserahan',
      description: 'Sabun, body lotion, lulur, dan perlengkapan mandi premium',
    ),
    CartItem(
      name: 'Paket Kue, Buah & Makanan Tradisional',
      price: 'Rp 340.000',
      imageAsset: 'assets/katalog/seserahan/Seseraham_kain.png',
      category: 'Seserahan',
      description: 'Aneka kue hantaran, buah segar, dan makanan tradisional',
    ),
    CartItem(
      name: 'Seserahan Paket Basic (5 Item)',
      price: 'Rp 750.000',
      imageAsset: 'assets/barang/seserahan_paket_lengkap.png',
      category: 'Seserahan',
      description: 'Pilihan ukuran paket Basic berisi 5 item seserahan',
    ),
    CartItem(
      name: 'Seserahan Paket Premium (7 Item)',
      price: 'Rp 1.150.000',
      imageAsset: 'assets/barang/seserahan_paket_lengkap.png',
      category: 'Seserahan',
      description: 'Pilihan ukuran paket Premium berisi 7 item seserahan',
    ),
    CartItem(
      name: 'Seserahan Paket Exclusive (9 Item)',
      price: 'Rp 1.650.000',
      imageAsset: 'assets/barang/seserahan_paket_lengkap.png',
      category: 'Seserahan',
      description: 'Pilihan ukuran paket Exclusive berisi 9 item seserahan mewah',
    ),

    // ── 2. HAMPERS (Isi Sebelumnya + Tambahan Lengkap) ──────────────────────
    CartItem(
      name: 'Hampers Pernikahan Premium',
      price: 'Rp 350.000',
      imageAsset: 'assets/katalog/hampers/Hampers Kue Kering_Cokelat.png',
      category: 'Hampers',
      description: 'Hampers pernikahan elegan untuk keluarga & kerabat',
    ),
    CartItem(
      name: 'Hampers Bunga Segar',
      price: 'Rp 230.000',
      imageAsset: 'assets/katalog/hampers/Hampers_Aromaterapi.png',
      category: 'Hampers',
      description: 'Rangkaian hampers dengan buket bunga segar pilihan',
    ),
    CartItem(
      name: 'Hampers Perawatan Diri',
      price: 'Rp 140.000',
      imageAsset: 'assets/katalog/hampers/Hampers_Buah.png',
      category: 'Hampers',
      description: 'Set hampers bodycare harian yang lembut & harum',
    ),
    CartItem(
      name: 'Hampers Makanan',
      price: 'Rp 245.000',
      imageAsset: 'assets/katalog/hampers/Hampers_Kue Kering.png',
      category: 'Hampers',
      description: 'Kue kering, cokelat premium, teh, dan kopi pilihan',
    ),
    CartItem(
      name: 'Hampers Perawatan & Aromaterapi',
      price: 'Rp 275.000',
      imageAsset: 'assets/katalog/hampers/Hampers_Kue Kering_Jus.png',
      category: 'Hampers',
      description: 'Lilin aromaterapi, sabun artisan, dan parfum eksklusif',
    ),
    CartItem(
      name: 'Hampers Orang Tua / Mertua',
      price: 'Rp 420.000',
      imageAsset: 'assets/katalog/hampers/Hampers_Snack_Gelas.png',
      category: 'Hampers',
      description: 'Bingkisan istimewa & elegan khusus orang tua / mertua',
    ),
    CartItem(
      name: 'Hampers Bridesmaid & Groomsmen',
      price: 'Rp 195.000',
      imageAsset: 'assets/katalog/hampers/Hampers_Snack_Madu.png',
      category: 'Hampers',
      description: 'Hadiah spesial untuk bridesmaid dan groomsmen',
    ),
    CartItem(
      name: 'Hampers Anniversary & Pasca Nikah',
      price: 'Rp 360.000',
      imageAsset: 'assets/katalog/hampers/Hampers_Snack_Tumblr.png',
      category: 'Hampers',
      description: 'Kado romantis untuk anniversary atau hadiah pasca pernikahan',
    ),

    // ── 3. MAHAR (Isi Sebelumnya + Tambahan Lengkap) ────────────────────────
    CartItem(
      name: 'Mahar Akrilik Premium',
      price: 'Rp 450.000',
      imageAsset: 'assets/katalog/mahar/Mahar_Al-Qur\'an CoverBlush Pink.png',
      category: 'Mahar',
      description: 'Wadah mahar akrilik transparan dengan dekorasi bunga',
    ),
    CartItem(
      name: 'Mahar Seperangkat Alat Sholat',
      price: 'Rp 320.000',
      imageAsset: 'assets/katalog/mahar/Mahar_Kalung Emas.png',
      category: 'Mahar',
      description: 'Mahar seperangkat alat sholat berhias elegan',
    ),
    CartItem(
      name: 'Mahar Uang Dekorasi',
      price: 'Rp 380.000',
      imageAsset: 'assets/katalog/mahar/Mahar_Kalung Liontin Ukir Emas.png',
      category: 'Mahar',
      description: 'Frame uang, dekorasi uang tunai bentuk bunga / kipas',
    ),
    CartItem(
      name: 'Mahar Logam Mulia / Emas',
      price: 'Rp 490.000',
      imageAsset: 'assets/katalog/mahar/Mahar_Logam Mulia (1g).png',
      category: 'Mahar',
      description: 'Kotak mahar eksklusif untuk logam mulia & perhiasan',
    ),
    CartItem(
      name: 'Mahar Alat Sholat Eksklusif',
      price: 'Rp 350.000',
      imageAsset: 'assets/katalog/mahar/Mahar_Mukena LipatBlush Pink.png',
      category: 'Mahar',
      description: 'Dekorasi mahar alat sholat lengkap dalam baki hias',
    ),
    CartItem(
      name: 'Mahar Al-Qur\'an dengan Hiasan',
      price: 'Rp 310.000',
      imageAsset: 'assets/katalog/mahar/Mahar_SajadahBlush Pink.png',
      category: 'Mahar',
      description: 'Al-Qur\'an cantik dengan hiasan bunga & kotak pelindung',
    ),
    CartItem(
      name: 'Custom Mahar Sesuai Request',
      price: 'Rp 420.000',
      imageAsset: 'assets/katalog/mahar/Mahar_Set Perlengkapan Sholat.png',
      category: 'Mahar',
      description: 'Custom tulisan nama pasangan, tanggal akad & warna tema',
    ),

    // ── 4. KOTAK CINCIN (Isi Sebelumnya + Tambahan Lengkap) ─────────────────
    CartItem(
      name: 'Kotak Cincin Kayu Rustic',
      price: 'Rp 125.000',
      imageAsset: 'assets/katalog/kotak_cincin/Kotak Cincin_Akrilik.png',
      category: 'Kotak Cincin',
      description: 'Kotak cincin kayu alami gaya rustic estetik',
    ),
    CartItem(
      name: 'Set Cincin & Kotak Beludru',
      price: 'Rp 3.000.000',
      imageAsset: 'assets/katalog/kotak_cincin/Kotak Cincin_Bulat Etnik.png',
      category: 'Kotak Cincin',
      description: 'Paket cincin pernikahan lengkap dengan kotak beludru',
    ),
    CartItem(
      name: 'Kotak Cincin Akad Nikah',
      price: 'Rp 145.000',
      imageAsset: 'assets/katalog/kotak_cincin/Kotak Cincin_Hexagon.png',
      category: 'Kotak Cincin',
      description: 'Wadah cincin akad nikah untuk satu atau sepasang cincin',
    ),
    CartItem(
      name: 'Kotak Cincin Tunangan / Lamaran',
      price: 'Rp 135.000',
      imageAsset: 'assets/katalog/kotak_cincin/Kotak Cincin_Kayu Geser.png',
      category: 'Kotak Cincin',
      description: 'Desain manis khusus momen tunangan dan lamaran',
    ),
    CartItem(
      name: 'Kotak Cincin Beludru, Kayu & Akrilik',
      price: 'Rp 165.000',
      imageAsset: 'assets/katalog/kotak_cincin/Kotak Cincin_Kayu Klasik.png',
      category: 'Kotak Cincin',
      description: 'Pilihan bahan premium beludru, kayu, atau akrilik bening',
    ),
    CartItem(
      name: 'Kotak Cincin Engraving Nama & Inisial',
      price: 'Rp 190.000',
      imageAsset: 'assets/katalog/kotak_cincin/Kotak Cincin_Kulit.png',
      category: 'Kotak Cincin',
      description: 'Kotak cincin custom ukiran nama & inisial (engraving)',
    ),
    CartItem(
      name: 'Bantal Cincin (Ring Pillow)',
      price: 'Rp 115.000',
      imageAsset: 'assets/barang/bantal_cincin.png',
      category: 'Kotak Cincin',
      description: 'Bantal cincin pita satin elegan untuk pembawa cincin',
    ),

    // ── 5. SOUVENIR (Isi Sebelumnya + Tambahan Lengkap) ─────────────────────
    CartItem(
      name: 'Souvenir Pernikahan Eksklusif',
      price: 'Rp 95.000',
      imageAsset: 'assets/katalog/souvenir/Souvenir_Handuk Kecil.png',
      category: 'Souvenir',
      description: 'Souvenir eksklusif kemasan cantik untuk tamu VIP',
    ),
    CartItem(
      name: 'Souvenir Mini Skincare Set',
      price: 'Rp 110.000',
      imageAsset: 'assets/katalog/souvenir/Souvenir_Keychain Mutiara.png',
      category: 'Souvenir',
      description: 'Paket souvenir mini skincare praktis & bermanfaat',
    ),
    CartItem(
      name: 'Souvenir Praktis (Tote Bag / Mug / Ganci)',
      price: 'Rp 18.000',
      imageAsset: 'assets/barang/souvenir_praktis.png',
      category: 'Souvenir',
      description: 'Pilihan tote bag, mug estetik, atau gantungan kunci',
    ),
    CartItem(
      name: 'Souvenir Makanan (Kue / Madu / Cokelat)',
      price: 'Rp 22.000',
      imageAsset: 'assets/barang/souvenir_makanan.png',
      category: 'Souvenir',
      description: 'Toples kue mini, madu murni, atau cokelat kemasan manis',
    ),
    CartItem(
      name: 'Souvenir Tanaman (Kaktus Mini / Sukulen)',
      price: 'Rp 25.000',
      imageAsset: 'assets/barang/souvenir_tanaman.png',
      category: 'Souvenir',
      description: 'Tanaman kaktus mini atau sukulen segar dengan pot mini',
    ),
    CartItem(
      name: 'Souvenir Custom Nama & Tanggal',
      price: 'Rp 20.000',
      imageAsset: 'assets/katalog/souvenir/Souvenir_Kipas Lipat.png',
      category: 'Souvenir',
      description: 'Stiker, pouch, atau sabun custom nama pengantin & tanggal',
    ),
    CartItem(
      name: 'Paket Bundling Souvenir (50 pcs)',
      price: 'Rp 750.000',
      imageAsset: 'assets/barang/souvenir_bundling.png',
      category: 'Souvenir',
      description: 'Paket bundling hemat souvenir pernikahan isi 50 pcs',
    ),
    CartItem(
      name: 'Paket Bundling Souvenir (100 pcs)',
      price: 'Rp 1.400.000',
      imageAsset: 'assets/barang/souvenir_bundling.png',
      category: 'Souvenir',
      description: 'Paket bundling hemat souvenir pernikahan isi 100 pcs',
    ),
    CartItem(
      name: 'Paket Bundling Souvenir (200 pcs)',
      price: 'Rp 2.600.000',
      imageAsset: 'assets/barang/souvenir_bundling.png',
      category: 'Souvenir',
      description: 'Paket bundling hemat souvenir pernikahan isi 200 pcs',
    ),

    // ── BARANG SATUAN (Isi Sebelumnya Tetap Dipertahankan) ──────────────────
    CartItem(
      name: 'Paket Facial Wash',
      price: 'Rp 110.000',
      imageAsset: 'assets/barang/facialwash.png',
      category: 'Barang',
      description: 'Pembersih wajah lembut untuk isi seserahan / hampers',
    ),
    CartItem(
      name: 'Cincin Pernikahan',
      price: 'Rp 3.000.000',
      imageAsset: 'assets/barang/cincin.png',
      category: 'Barang',
      description: 'Sepasang cincin pernikahan elegan berkualitas tinggi',
    ),
  ];

  static const Map<String, String> _categorySubtitles = {
    'Seserahan': 'Paket barang hantaran dari pihak mempelai pria ke wanita',
    'Hampers': 'Untuk kado tamu, keluarga, atau hadiah pasangan',
    'Mahar': 'Tampilan dekorasi dan wadah mahar eksklusif',
    'Kotak Cincin': 'Wadah cincin akad nikah, lamaran & ring pillow',
    'Souvenir': 'Bingkisan pilihan untuk dibagikan ke tamu undangan',
  };

  static const List<Map<String, String>> _categories = [
    {'name': 'Seserahan', 'image': 'assets/ikon/ikonseserahan.png'},
    {'name': 'Hampers', 'image': 'assets/ikon/ikonhampers.png'},
    {'name': 'Mahar', 'image': 'assets/ikon/ikonmahar.png'},
    {'name': 'Kotak Cincin', 'image': 'assets/ikon/ikonkotakcincin.png'},
    {'name': 'Souvenir', 'image': 'assets/ikon/ikonsouvenir.png'},
  ];

  late String _selectedCategory = widget.initialCategory;
  String _searchQuery = '';

  @override
  void didUpdateWidget(covariant CartPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategory != oldWidget.initialCategory &&
        widget.initialCategory != _selectedCategory) {
      _selectedCategory = widget.initialCategory;
    }
  }

  void _setCategory(String category) {
    setState(() => _selectedCategory = category);
    widget.onCategoryChanged?.call(category);
  }

  void _openSheetForProduct(CartItem product) {
    showProductPackageSheet(
      context: context,
      product: product,
      onAddToCart: (item, qty) {
        if (widget.onAddPackage != null) {
          widget.onAddPackage!(item, qty);
        } else {
          for (int i = 0; i < qty; i++) {
            widget.onIncrease(item.name);
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${item.name} ($qty paket) ditambahkan ke keranjang'),
            duration: const Duration(seconds: 2),
            backgroundColor: darkPink,
          ),
        );
      },
      onBuyNow: (item, qty) {
        if (widget.onAddPackage != null) {
          widget.onAddPackage!(item, qty);
        } else {
          for (int i = 0; i < qty; i++) {
            widget.onIncrease(item.name);
          }
        }
        final clean = (item.price ?? '0')
            .replaceAll('Rp', '')
            .replaceAll('.', '')
            .replaceAll(',', '')
            .replaceAll(' ', '');
        final unitPrice = double.tryParse(clean) ?? 0.0;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CheckoutPage(
              items: [item.copyWith(quantity: qty)],
              totalPrice: unitPrice * qty,
              onOrderSuccess: widget.onOrderSuccess,
            ),
          ),
        );
      },
    );
  }

  Widget _buildCartItemsList() {
    if (widget.items.isEmpty) {
      return Container(
        margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFECD6E8)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: softPink,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shopping_cart_outlined,
                color: darkPink,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Keranjang Belanja Kosong',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Pilih paket di bawah untuk menambah ke keranjang',
                    style: TextStyle(fontSize: 10, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8D0E3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.shopping_bag_outlined,
                size: 16,
                color: darkPink,
              ),
              const SizedBox(width: 6),
              Text(
                'Paket di Keranjang (${widget.items.length})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: darkPink,
                ),
              ),
            ],
          ),
          const Divider(height: 16),
          ...widget.items.map((item) {
            final clean = (item.price ?? '0')
                .replaceAll('Rp', '')
                .replaceAll('.', '')
                .replaceAll(',', '')
                .replaceAll(' ', '');
            final unitPrice = double.tryParse(clean) ?? 0.0;
            final itemSubtotal = unitPrice * item.quantity;
            final subtotalFormatted =
                'Rp ${itemSubtotal.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 44,
                      height: 44,
                      color: softPink,
                      child: item.imageAsset != null
                          ? Image.asset(item.imageAsset!, fit: BoxFit.contain)
                          : const Icon(
                              Icons.card_giftcard,
                              size: 24,
                              color: pink,
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${item.price ?? ""} / paket',
                          style: const TextStyle(fontSize: 10, color: muted),
                        ),
                        Text(
                          subtotalFormatted,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: darkPink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: softPink,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2C0DB)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _quantityButton(
                          icon: Icons.remove,
                          tooltip: 'Kurangi paket',
                          onPressed: () => widget.onDecrease(item.name),
                          small: true,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            '${item.quantity} Paket',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: darkPink,
                            ),
                          ),
                        ),
                        _quantityButton(
                          icon: Icons.add,
                          tooltip: 'Tambah paket',
                          onPressed: () => widget.onIncrease(item.name),
                          small: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: Colors.grey,
                    ),
                    tooltip: 'Hapus paket',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: () {
                      if (widget.onRemove != null) {
                        widget.onRemove!(item.name);
                      } else {
                        widget.onDecrease(item.name);
                      }
                    },
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AdminRepository.productNotifier,
      builder: (context, _, __) {
        final liveCatalog = AdminRepository.products
            .where((p) => !p.isHidden)
            .map((p) => p.toCartItem())
            .toList();
        final sourceProducts = widget.isBarangCatalog
            ? _barangProducts
            : (liveCatalog.isNotEmpty ? liveCatalog : _products);
        final visibleProducts = sourceProducts.where((product) {
          final matchesCategory =
              _selectedCategory == 'Semua' || product.category == _selectedCategory;
          final matchesSearch = product.name.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          );
          return matchesCategory && matchesSearch;
        }).toList();

        return Container(
      color: Colors.white,
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(),
        Expanded(
          child: CustomScrollView(
            physics: const ClampingScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.72,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final rawProduct = visibleProducts[index];
                    const katalogAssets = {
                      'Seserahan': [
                        'assets/katalog/seserahan/Seseraham_kain.png',
                        'assets/katalog/seserahan/Seserahan_alat_mandi.png',
                        'assets/katalog/seserahan/Seserahan_alat_sholat.png',
                        'assets/katalog/seserahan/Seserahan_alat_sholat2.png',
                        'assets/katalog/seserahan/Seserahan_makanan.png',
                        'assets/katalog/seserahan/Seserahan_sepatu.png',
                        'assets/katalog/seserahan/Seserahan_skincare.png',
                        'assets/katalog/seserahan/Sesesrahan_kalung.png',
                      ],
                      'Hampers': [
                        'assets/katalog/hampers/Hampers Kue Kering_Cokelat.png',
                        'assets/katalog/hampers/Hampers_Aromaterapi.png',
                        'assets/katalog/hampers/Hampers_Buah.png',
                        'assets/katalog/hampers/Hampers_Kue Kering.png',
                        'assets/katalog/hampers/Hampers_Kue Kering_Jus.png',
                        'assets/katalog/hampers/Hampers_Snack_Gelas.png',
                        'assets/katalog/hampers/Hampers_Snack_Madu.png',
                        'assets/katalog/hampers/Hampers_Snack_Tumblr.png',
                      ],
                      'Mahar': [
                        'assets/katalog/mahar/Mahar_Al-Qur\'an CoverBlush Pink.png',
                        'assets/katalog/mahar/Mahar_Kalung Emas.png',
                        'assets/katalog/mahar/Mahar_Kalung Liontin Ukir Emas.png',
                        'assets/katalog/mahar/Mahar_Logam Mulia (1g).png',
                        'assets/katalog/mahar/Mahar_Mukena LipatBlush Pink.png',
                        'assets/katalog/mahar/Mahar_SajadahBlush Pink.png',
                        'assets/katalog/mahar/Mahar_Set Perlengkapan Sholat.png',
                        'assets/katalog/mahar/Mahar_Tasbih MutiaraBlush Pink.png',
                      ],
                      'Kotak Cincin': [
                        'assets/katalog/kotak_cincin/Kotak Cincin_Akrilik.png',
                        'assets/katalog/kotak_cincin/Kotak Cincin_Bulat Etnik.png',
                        'assets/katalog/kotak_cincin/Kotak Cincin_Hexagon.png',
                        'assets/katalog/kotak_cincin/Kotak Cincin_Kayu Geser.png',
                        'assets/katalog/kotak_cincin/Kotak Cincin_Kayu Klasik.png',
                        'assets/katalog/kotak_cincin/Kotak Cincin_Kulit.png',
                        'assets/katalog/kotak_cincin/Kotak Cincin_Penyangga Bunga.png',
                        'assets/katalog/kotak_cincin/Kotak Cincin_Velvet.png',
                      ],
                      'Souvenir': [
                        'assets/katalog/souvenir/Souvenir_Handuk Kecil.png',
                        'assets/katalog/souvenir/Souvenir_Keychain Mutiara.png',
                        'assets/katalog/souvenir/Souvenir_Kipas Lipat.png',
                        'assets/katalog/souvenir/Souvenir_Lilin Aromaterapi_Blush Rose_.png',
                        'assets/katalog/souvenir/Souvenir_Pembatas Buku (Bookmark).png',
                        'assets/katalog/souvenir/Souvenir_Pengharum Ruangan.png',
                        'assets/katalog/souvenir/Souvenir_Pouch Serut Blush Pink.png',
                        'assets/katalog/souvenir/Souvenir_Set Piring.png',
                      ],
                    };
                    final catAssets = katalogAssets[rawProduct.category];
                    final product = catAssets == null
                        ? rawProduct
                        : CartItem(
                            name: rawProduct.name,
                            price: rawProduct.price,
                            imageAsset: catAssets[index % catAssets.length],
                            category: rawProduct.category,
                            description: rawProduct.description,
                            quantity: rawProduct.quantity,
                          );
                    final matchingItems = widget.items.where(
                      (item) => item.name == product.name,
                    );
                    final quantity = matchingItems.isEmpty
                        ? 0
                        : matchingItems.first.quantity;
                    return _buildProductCard(product, quantity);
                  }, childCount: visibleProducts.length),
                ),
              ),
            ],
          ),
        ),
        _buildCheckoutBar(context),
      ],
    ),
    );
      },
    );
  }

  Widget _buildHeader() {
    final topPadding = math.max(MediaQuery.paddingOf(context).top, 14.0) + 6.0;
    final user = supabase.auth.currentUser;
    final rawName = _safeString(user?.userMetadata?['full_name']).isNotEmpty
        ? _safeString(user?.userMetadata?['full_name'])
        : (_safeString(DemoAccount.name).isNotEmpty ? DemoAccount.name! : 'Pengguna');
    final greetingText = user == null ? 'Hai, Pelanggan' : 'Hai, $rawName';

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEBC1E6), Color(0xFFE2B4DC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFAC579C).withOpacity(0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Aset cuaca 3D menempel rata kiri di header Keranjang seperti desain Figma
          Positioned(
            left: 0,
            top: topPadding - 4,
            child: const WeatherIcon(size: 56),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, topPadding + 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Baris sapaan kanan atas ("Hai, ...")
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      greetingText,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2C2C2C),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 1. Kolom Pencarian Lega & Nyaman
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.search, color: darkPink, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    onChanged: (value) => setState(() => _searchQuery = value),
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF2C2C2C)),
                    decoration: const InputDecoration(
                      hintText: 'Cari seserahan, souvenir, parcel dan lain lain',
                      hintStyle: TextStyle(fontSize: 11.5, color: Color(0xFF9E9E9E)),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  GestureDetector(
                    onTap: () => setState(() => _searchQuery = ''),
                    child: const Icon(Icons.close, size: 18, color: Colors.grey),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 2. Selektor Mode: Melayani Pickup vs Delivery
          const DeliveryModeSelectorWidget(fontSize: 10.5),

          const SizedBox(height: 12),

          // 3. Dropdown Kategori & Ikon Keranjang
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: (widget.isBarangCatalog ? _barangCategories : _categories)
                            .any((c) => c['name'] == _selectedCategory)
                        ? _selectedCategory
                        : null,
                    hint: const Text(
                      'Kategori',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF2C2C2C),
                      ),
                    ),
                    icon: const Padding(
                      padding: EdgeInsets.only(left: 12),
                      child: Icon(
                        Icons.keyboard_arrow_down,
                        color: Color(0xFF2C2C2C),
                        size: 20,
                      ),
                    ),
                    dropdownColor: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    items: (widget.isBarangCatalog ? _barangCategories : _categories).map((category) {
                      final name = category['name']!;
                      return DropdownMenuItem<String>(
                        value: name,
                        child: Text(
                          name,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF2C2C2C),
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) _setCategory(val);
                    },
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Icon(
                  Icons.shopping_cart_outlined,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
        ],
      ),
    );
  }

  Widget _buildProductCard(CartItem product, int quantity) {
    return GestureDetector(
      onTap: () => _openSheetForProduct(product),
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _buildUniversalImage(
                          product.imageAsset ?? '',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 4,
                  bottom: 12,
                  child: quantity == 0
                      ? GestureDetector(
                          onTap: () => _openSheetForProduct(product),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: darkPink,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 3,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.add,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            color: darkPink,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 3,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _quantityButton(
                                icon: Icons.remove,
                                tooltip: 'Kurangi ${product.name}',
                                onPressed: () =>
                                    widget.onDecrease(product.name),
                                small: true,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: Text(
                                  '$quantity',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              _quantityButton(
                                icon: Icons.add,
                                tooltip: 'Tambah ${product.name}',
                                onPressed: () =>
                                    widget.onIncrease(product.name),
                                small: true,
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            product.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: Color(0xFF2C2C2C),
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
          if (product.description != null && product.description!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              product.description!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 8.5,
                color: muted,
              ),
            ),
          ],
          const SizedBox(height: 2),
          Text(
            product.price!,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 10.5,
              color: darkPink,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quantityButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool small = false,
  }) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: BoxConstraints.tightFor(
        width: small ? 25 : 30,
        height: small ? 25 : 30,
      ),
      icon: Icon(icon, color: Colors.white, size: small ? 14 : 18),
    );
  }

  Widget _buildCheckoutBar(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    final totalQty = widget.items.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );
    final totalPrice = widget.items.fold<double>(0.0, (sum, item) {
      final clean = (item.price ?? '0')
          .replaceAll('Rp', '')
          .replaceAll('.', '')
          .replaceAll(',', '')
          .replaceAll(' ', '');
      return sum + (double.tryParse(clean) ?? 0) * item.quantity;
    });

    final priceFormatted =
        'Rp ${totalPrice.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$totalQty Paket dipilih',
                  style: const TextStyle(fontSize: 11, color: muted),
                ),
                Text(
                  priceFormatted,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: darkPink,
                  ),
                ),
              ],
            ),
            const Spacer(),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CheckoutPage(
                      items: widget.items,
                      totalPrice: totalPrice,
                      onOrderSuccess: widget.onOrderSuccess,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.payment, size: 16),
              label: const Text(
                'Lanjut ke Pembayaran',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: darkPink,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── HALAMAN CHECKOUT ───────────────────────────────────────────────────────

// ─── HALAMAN CHECKOUT & MIDTRANS ──────────────────────────────────────────────

class CheckoutPage extends StatefulWidget {
  final List<CartItem> items;
  final double totalPrice;
  final VoidCallback? onOrderSuccess;

  const CheckoutPage({
    super.key,
    required this.items,
    required this.totalPrice,
    this.onOrderSuccess,
  });

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  // Pengiriman: 'Delivery' atau 'Pickup'
  String _deliveryType = 'Delivery';

  // Form Delivery
  final _addressController = TextEditingController();
  final _courierNotesController = TextEditingController();
  final _recipientNameController = TextEditingController();
  final _recipientPhoneController = TextEditingController();
  String _selectedCourier = 'Reguler (J&T / SiCepat)';
  double _shippingFee = 15000.0;

  // Form Pick Up
  String _pickupStore = 'Parselin Gallery & Studio - Jl. Kemang Raya No. 45, Jakarta Selatan';
  String _pickupDateOption = 'Besok';
  String _pickupTimeSlot = 'Siang (13.00 - 16.00 WIB)';
  final _pickupNotesController = TextEditingController();

  // Metode Pembayaran Midtrans
  String _midtransChannel = 'QRIS'; // 'QRIS', 'VA_BCA', 'VA_MANDIRI', 'VA_BRI', 'VA_BNI', 'GOPAY', 'CC'

  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _deliveryType = appDeliveryPreference.value;
    final user = supabase.auth.currentUser;
    final name = _safeString(user?.userMetadata?['full_name']);
    final phone = _safeString(user?.userMetadata?['phone']);

    _recipientNameController.text = name.isNotEmpty ? name : (_safeString(DemoAccount.name).isNotEmpty ? DemoAccount.name! : 'Pelanggan');
    _recipientPhoneController.text = phone.isNotEmpty ? phone : (_safeString(DemoAccount.phone).isNotEmpty ? DemoAccount.phone! : '');
  }

  @override
  void dispose() {
    _addressController.dispose();
    _courierNotesController.dispose();
    _recipientNameController.dispose();
    _recipientPhoneController.dispose();
    _pickupNotesController.dispose();
    super.dispose();
  }

  String _formatPrice(double price) {
    return 'Rp ${price.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
  }

  double get _currentShippingCost {
    if (_deliveryType == 'Pickup') return 0.0;
    return _shippingFee;
  }

  double get _grandTotal => widget.totalPrice + _currentShippingCost;

  String _getChannelName(String channel) {
    switch (channel) {
      case 'QRIS':
        return 'QRIS (GoPay, OVO, DANA, BCA, Semua Bank)';
      case 'VA_BCA':
        return 'BCA Virtual Account';
      case 'VA_MANDIRI':
        return 'Mandiri Bill Payment';
      case 'VA_BRI':
        return 'BRI Virtual Account (BRIVA)';
      case 'VA_BNI':
        return 'BNI Virtual Account';
      case 'GOPAY':
        return 'GoPay / ShopeePay';
      case 'CC':
        return 'Kartu Kredit / Debit Online';
      default:
        return 'Pembayaran Online';
    }
  }

  // Buka Sheet Pembayaran Snap Midtrans yang Interaktif
  void _openMidtransSnapSheet() {
    // Validasi form
    if (_deliveryType == 'Delivery') {
      if (_addressController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Mohon masukkan alamat lengkap pengiriman'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
    }

    if (_recipientNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ Mohon masukkan nama penerima/pengambil'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (_recipientPhoneController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ Mohon masukkan nomor telepon aktif'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final user = supabase.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan login terlebih dahulu untuk menyelesaikan pembayaran'),
          backgroundColor: darkPink,
        ),
      );
      return;
    }

    final orderId = 'PRSL-${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}${DateTime.now().day.toString().padLeft(2, '0')}-${math.Random().nextInt(9000) + 1000}';
    final midtransTrxId = 'TRX-MID-${DateTime.now().millisecondsSinceEpoch.toString().substring(4)}';

    // Virtual account dummy number yang konsisten
    final vaNumber = '8808${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setSheetState) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header Konfirmasi Pembayaran
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: const BoxDecoration(
                    color: Color(0xFF132B45),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.payment, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 10),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Konfirmasi Pembayaran',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Terverifikasi Instan & Otomatis',
                                style: TextStyle(
                                  color: Color(0xFF86A8CF),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetCtx),
                        icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                        tooltip: 'Batal',
                      ),
                    ],
                  ),
                ),

                // Order summary bar
                Container(
                  width: double.infinity,
                  color: const Color(0xFFF4F7FB),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Order #$orderId',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF555555),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            _getChannelName(_midtransChannel),
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF0070BA),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Total Pembayaran',
                            style: TextStyle(fontSize: 10, color: Color(0xFF777777)),
                          ),
                          Text(
                            _formatPrice(_grandTotal),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF132B45),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // Banner Instruksi Saluran
                      if (_midtransChannel == 'QRIS') ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: Colors.red.shade200),
                                    ),
                                    child: const Text(
                                      'QRIS NASIONAL',
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Scan dengan e-Wallet atau M-Banking',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              // QR Code Box Visual
                              Container(
                                width: 180,
                                height: 180,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.08),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    const Icon(Icons.qr_code_2, size: 160, color: Color(0xFF1A202C)),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: Colors.red, width: 1.5),
                                      ),
                                      child: const Text(
                                        'QRIS',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Dapat di-scan dengan: GoPay, OVO, DANA, BCA Mobile, Livin, BRImo, LinkAja',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 10, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      ] else if (_midtransChannel.startsWith('VA_')) ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.account_balance, color: Color(0xFF0070BA), size: 20),
                                  const SizedBox(width: 8),
                                  Text(
                                    _midtransChannel == 'VA_BCA'
                                        ? 'BCA Virtual Account'
                                        : _midtransChannel == 'VA_MANDIRI'
                                            ? 'Mandiri Bill Payment'
                                            : _midtransChannel == 'VA_BRI'
                                                ? 'BRI Virtual Account (BRIVA)'
                                                : 'BNI Virtual Account',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ],
                              ),
                              const Divider(height: 20),
                              const Text('Nomor Virtual Account:', style: TextStyle(fontSize: 11, color: Colors.grey)),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    vaNumber,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.2,
                                      color: Color(0xFF132B45),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () {
                                      Clipboard.setData(ClipboardData(text: vaNumber));
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Nomor Virtual Account disalin ke clipboard!'),
                                          duration: Duration(seconds: 1),
                                        ),
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0070BA).withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Row(
                                        children: [
                                          Icon(Icons.copy, size: 14, color: Color(0xFF0070BA)),
                                          SizedBox(width: 4),
                                          Text(
                                            'Salin',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF0070BA),
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              const Text('Nama Merchant: PARSELIN SESERAHAN INDONESIA', style: TextStyle(fontSize: 11, color: Color(0xFF555555))),
                            ],
                          ),
                        ),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.wallet, color: Color(0xFF0070BA), size: 28),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _getChannelName(_midtransChannel),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    const Text('Pembayaran instan langsung dari aplikasi e-wallet Anda.', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 20),

                      // Info Rincian Pengiriman di Sheet
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFFEDD5)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _deliveryType == 'Delivery' ? Icons.local_shipping : Icons.storefront,
                              size: 20,
                              color: const Color(0xFFC2410C),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _deliveryType == 'Delivery'
                                    ? 'Pengiriman via $_selectedCourier ke ${_addressController.text.trim()}'
                                    : 'Ambil Sendiri di Toko ($_pickupDateOption, $_pickupTimeSlot)',
                                style: const TextStyle(fontSize: 11, color: Color(0xFF9A3412)),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Tombol Eksekusi Pembayaran Midtrans
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0070BA),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 2,
                          ),
                          onPressed: _isProcessing
                              ? null
                              : () async {
                                  setSheetState(() => _isProcessing = true);
                                  Navigator.pop(sheetCtx); // Tutup sheet
                                  await _processConfirmedMidtransPayment(
                                    orderId: orderId,
                                    midtransTrxId: midtransTrxId,
                                  );
                                },
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_outline, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Selesaikan Pembayaran Sekarang (Simulasi)',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () => Navigator.pop(sheetCtx),
                        child: const Text('Batal Pembayaran', style: TextStyle(color: Colors.grey, fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Proses Final: Insert Database Supabase & Kurangi Stok Otomatis
  Future<void> _processConfirmedMidtransPayment({
    required String orderId,
    required String midtransTrxId,
  }) async {
    setState(() => _isProcessing = true);

    final user = supabase.auth.currentUser;
    if (user == null) {
      setState(() => _isProcessing = false);
      return;
    }

    final recipientName = _recipientNameController.text.trim();
    final recipientPhone = _recipientPhoneController.text.trim();
    final deliveryAddress = _deliveryType == 'Delivery'
        ? _addressController.text.trim()
        : 'Pickup di $_pickupStore ($_pickupDateOption, $_pickupTimeSlot)';
    final shippingCost = _currentShippingCost;
    final grandTotal = _grandTotal;
    final paymentChannelName = _getChannelName(_midtransChannel);

    try {
      // 1. Simpan Header Order ke Supabase (tabel orders) dengan auto-adaptasi kolom
      Map<String, dynamic> orderPayload = {
        'user_id': user.id,
        'order_number': orderId,
        'total_price': grandTotal,
        'shipping_cost': shippingCost,
        'delivery_type': _deliveryType,
        'delivery_method': '$_deliveryType ($_selectedCourier)',
        'delivery_address': deliveryAddress,
        'recipient_name': recipientName,
        'recipient_phone': recipientPhone,
        'pickup_date': _deliveryType == 'Pickup' ? _pickupDateOption : null,
        'pickup_time': _deliveryType == 'Pickup' ? _pickupTimeSlot : null,
        'pickup_store': _deliveryType == 'Pickup' ? _pickupStore : null,
        'notes': _deliveryType == 'Delivery'
            ? _courierNotesController.text.trim()
            : _pickupNotesController.text.trim(),
        'payment_gateway': 'Midtrans',
        'payment_method': paymentChannelName,
        'payment_status': 'settlement',
        'midtrans_order_id': orderId,
        'midtrans_transaction_id': midtransTrxId,
        'status': 'Diproses',
      };

      Map<String, dynamic>? createdOrder;
      // Loop cerdas: jika ada kolom yang belum ada di skema database, hapus kolom tersebut dan retry otomatis
      for (int attempt = 0; attempt < 15; attempt++) {
        try {
          final orderRes = await supabase.from('orders').insert(orderPayload).select().maybeSingle();
          createdOrder = orderRes;
          break;
        } catch (err) {
          final errStr = err.toString();
          final match = RegExp(r"Could not find the '([^']+)' column").firstMatch(errStr);
          if (match != null) {
            final missingCol = match.group(1);
            if (missingCol != null && orderPayload.containsKey(missingCol)) {
              debugPrint('Auto-adapting order schema: removing non-existent column $missingCol');
              orderPayload.remove(missingCol);
              continue;
            }
          }
          // Jika error lain atau kolom tidak terdeteksi regex, coba payload paling minimal yang esensial
          if (attempt >= 10 && orderPayload.length > 3) {
            orderPayload = {
              'user_id': user.id,
              'total_price': grandTotal,
              'status': 'Diproses',
            };
            continue;
          }
          debugPrint('Order insert error: $err');
          break;
        }
      }

      final dbOrderId = createdOrder != null ? createdOrder['id'] : null;

      // 2. Simpan order_items ke Supabase (tabel order_items) dengan auto-adaptasi kolom
      if (dbOrderId != null) {
        List<Map<String, dynamic>> itemsPayload = widget.items.map((item) {
          final clean = (item.price ?? '0')
              .replaceAll('Rp', '')
              .replaceAll('.', '')
              .replaceAll(',', '')
              .replaceAll(' ', '');
          final unitPrice = double.tryParse(clean) ?? 0.0;
          return {
            'order_id': dbOrderId,
            'product_name': item.name,
            'price': unitPrice,
            'quantity': item.quantity,
            'subtotal': unitPrice * item.quantity,
          };
        }).toList();

        for (int attempt = 0; attempt < 5; attempt++) {
          try {
            await supabase.from('order_items').insert(itemsPayload);
            break;
          } catch (e) {
            final errStr = e.toString();
            final match = RegExp(r"Could not find the '([^']+)' column").firstMatch(errStr);
            if (match != null) {
              final missingCol = match.group(1);
              if (missingCol != null) {
                debugPrint('Auto-adapting order_items schema: removing $missingCol');
                for (final itemMap in itemsPayload) {
                  itemMap.remove(missingCol);
                }
                continue;
              }
            }
            debugPrint('Error inserting order items: $e');
            break;
          }
        }
      }

      // 3. MUTASI STOK: Kurangi Stok Produk & Catat Log KELUAR di Supabase & AdminRepository
      try {
        await AdminRepository.recordCheckout(
          widget.items,
          orderNumber: orderId,
          customerName: recipientName,
        );
      } catch (e) {
        debugPrint('Error recording checkout stock mutation: $e');
      }

      // 4. INSTAN KONEKSI KE RIWAYAT & ADMIN: Buat AppOrder & Masukkan ke AdminRepository
      final newAppOrder = AppOrder(
        id: dbOrderId?.toString() ?? 'ord_${DateTime.now().millisecondsSinceEpoch}',
        orderNumber: orderId,
        userId: user.id,
        customerName: recipientName.isNotEmpty
            ? recipientName
            : (_safeString(user.userMetadata?['full_name']).isNotEmpty
                ? _safeString(user.userMetadata?['full_name'])
                : (_safeString(DemoAccount.name).isNotEmpty ? DemoAccount.name! : 'Pelanggan')),
        customerPhone: recipientPhone.isNotEmpty
            ? recipientPhone
            : (_safeString(user.userMetadata?['phone']).isNotEmpty
                ? _safeString(user.userMetadata?['phone'])
                : (_safeString(DemoAccount.phone).isNotEmpty ? DemoAccount.phone! : '-')),
        totalPrice: grandTotal,
        shippingCost: shippingCost,
        deliveryType: _deliveryType,
        deliveryMethod: '$_deliveryType ($_selectedCourier)',
        deliveryAddress: deliveryAddress,
        pickupDate: _deliveryType == 'Pickup' ? _pickupDateOption : null,
        pickupTime: _deliveryType == 'Pickup' ? _pickupTimeSlot : null,
        pickupStore: _deliveryType == 'Pickup' ? _pickupStore : null,
        notes: _deliveryType == 'Delivery'
            ? _courierNotesController.text.trim()
            : _pickupNotesController.text.trim(),
        paymentGateway: 'Midtrans',
        paymentMethod: paymentChannelName,
        paymentStatus: 'settlement',
        midtransOrderId: orderId,
        midtransTransactionId: midtransTrxId,
        status: 'Diterima',
        createdAt: DateTime.now(),
        items: List<CartItem>.from(widget.items),
      );

      // Tambahkan ke AdminRepository langsung agar instan tampil di tab Riwayat & tab Admin Orders
      AdminRepository.addOrder(newAppOrder);

      if (mounted) {
        // 5. Tampilkan Faktur / Receipt Pembayaran Berhasil dengan Tombol Lacak Pesanan
        _showPaymentSuccessReceipt(
          order: newAppOrder,
          orderId: orderId,
          midtransTrxId: midtransTrxId,
          grandTotal: grandTotal,
          shippingCost: shippingCost,
          paymentMethod: paymentChannelName,
          recipientName: recipientName,
          recipientPhone: recipientPhone,
          deliveryAddress: deliveryAddress,
        );
      }
    } catch (e) {
      debugPrint('Error placing order: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memproses pesanan: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // Dialog Faktur / Struk Pembayaran Digital Sukses
  void _showPaymentSuccessReceipt({
    required AppOrder order,
    required String orderId,
    required String midtransTrxId,
    required double grandTotal,
    required double shippingCost,
    required String paymentMethod,
    required String recipientName,
    required String recipientPhone,
    required String deliveryAddress,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Badge Sukses
              Container(
                width: 68,
                height: 68,
                decoration: const BoxDecoration(
                  color: Color(0xFFE8F5E9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded, color: Colors.green, size: 48),
              ),
              const SizedBox(height: 14),
              const Text(
                'Pembayaran Berhasil!',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'PEMBAYARAN LUNAS (TERVERIFIKASI)',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Rincian Struk Pembelian
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _receiptRow('No. Pesanan', orderId),
                    const SizedBox(height: 6),
                    _receiptRow('No. Referensi Transaksi', midtransTrxId),
                    const SizedBox(height: 6),
                    _receiptRow('Waktu Transaksi', '${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year} ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')} WIB'),
                    const Divider(height: 18),
                    _receiptRow('Metode', _deliveryType == 'Delivery' ? '🚚 Delivery (Diantar)' : '🏬 Pick Up (Ambil di Toko)'),
                    const SizedBox(height: 6),
                    _receiptRow('Penerima/Pengambil', '$recipientName ($recipientPhone)'),
                    const SizedBox(height: 6),
                    _receiptRow('Tujuan/Outlet', deliveryAddress),
                    const Divider(height: 18),
                    _receiptRow('Pembayaran', paymentMethod),
                    const SizedBox(height: 6),
                    _receiptRow('Subtotal Produk', _formatPrice(widget.totalPrice)),
                    const SizedBox(height: 6),
                    _receiptRow('Ongkos Kirim', _deliveryType == 'Pickup' ? 'Gratis (Rp 0)' : _formatPrice(shippingCost)),
                    const Divider(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Bayar Lunas',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          _formatPrice(grandTotal),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: darkPink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 1. Tombol Lacak Status Pesanan Live Langsung
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: darkPink,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () {
                    Navigator.pop(dialogCtx); // Tutup dialog receipt
                    Navigator.pop(context); // Tutup checkout page
                    widget.onOrderSuccess?.call(); // Pindah ke tab riwayat
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OrderTrackingPage(order: order),
                      ),
                    );
                  },
                  icon: const Icon(Icons.timeline_rounded, size: 18),
                  label: const Text(
                    'Lacak Status Pesanan Live',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // 2. Tombol Navigasi ke Riwayat Pesanan
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: darkPink,
                    side: const BorderSide(color: darkPink),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () {
                    Navigator.pop(dialogCtx); // Tutup dialog receipt
                    Navigator.pop(context); // Tutup checkout page
                    widget.onOrderSuccess?.call(); // Pindah ke tab riwayat
                  },
                  child: const Text(
                    'Lihat Riwayat Pesanan',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _receiptRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        title: const Text(
          'Konfirmasi & Pembayaran',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        backgroundColor: softPink,
        foregroundColor: darkPink,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Tipe Pengambilan / Pengantaran (Delivery vs Pick Up)
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(6),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _deliveryType = 'Delivery');
                              appDeliveryPreference.value = 'Delivery';
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: _deliveryType == 'Delivery' ? darkPink : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.local_shipping_outlined,
                                    size: 18,
                                    color: _deliveryType == 'Delivery' ? Colors.white : muted,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Delivery (Kirim)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: _deliveryType == 'Delivery' ? Colors.white : muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _deliveryType = 'Pickup');
                              appDeliveryPreference.value = 'Pickup';
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: _deliveryType == 'Pickup' ? darkPink : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.storefront_outlined,
                                    size: 18,
                                    color: _deliveryType == 'Pickup' ? Colors.white : muted,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Pick Up (Ambil)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: _deliveryType == 'Pickup' ? Colors.white : muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. Formulir Berdasarkan Pilihan (Delivery / Pick Up)
                  if (_deliveryType == 'Delivery') ...[
                    // Form Delivery
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.location_on_outlined, size: 18, color: darkPink),
                              SizedBox(width: 6),
                              Text(
                                'Alamat Pengiriman Lengkap',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _addressController,
                            maxLines: 2,
                            style: const TextStyle(fontSize: 12),
                            decoration: InputDecoration(
                              hintText: 'Nama jalan, No. rumah, RT/RW, Kelurahan, Kecamatan, Kota...',
                              hintStyle: const TextStyle(fontSize: 11, color: muted),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: pink)),
                              contentPadding: const EdgeInsets.all(12),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text('Catatan untuk Kurir (Opsional):', style: TextStyle(fontSize: 11, color: Colors.grey)),
                          const SizedBox(height: 4),
                          TextField(
                            controller: _courierNotesController,
                            style: const TextStyle(fontSize: 12),
                            decoration: InputDecoration(
                              hintText: 'Contoh: Titip di pos satpam / pagar warna hitam',
                              hintStyle: const TextStyle(fontSize: 11, color: muted),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: pink)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text('Opsi Layanan Ekspedisi:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() {
                                    _selectedCourier = 'Reguler (J&T / SiCepat)';
                                    _shippingFee = 15000.0;
                                  }),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: _shippingFee == 15000 ? softPink : Colors.transparent,
                                      border: Border.all(color: _shippingFee == 15000 ? darkPink : const Color(0xFFE2E8F0)),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Reguler (2-3 hari)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _shippingFee == 15000 ? darkPink : Colors.black87)),
                                        const SizedBox(height: 2),
                                        const Text('Rp 15.000', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() {
                                    _selectedCourier = 'Express (GoSend / Grab)';
                                    _shippingFee = 25000.0;
                                  }),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: _shippingFee == 25000 ? softPink : Colors.transparent,
                                      border: Border.all(color: _shippingFee == 25000 ? darkPink : const Color(0xFFE2E8F0)),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Express / Instant', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _shippingFee == 25000 ? darkPink : Colors.black87)),
                                        const SizedBox(height: 2),
                                        const Text('Rp 25.000', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // Form Pick Up
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFBF4FA),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFEED5EA)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.storefront, color: primaryPurple, size: 28),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Galeri & Studio Parselin Jakarta',
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Jl. Kemang Raya No. 45, Jakarta Selatan (09.00 - 20.00 WIB)',
                                        style: TextStyle(fontSize: 10, color: Color(0xFF666666)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text('Pilihan Tanggal Pengambilan:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: ['Hari Ini', 'Besok', 'Lusa'].map((opt) {
                              final sel = _pickupDateOption == opt;
                              return ChoiceChip(
                                label: Text(opt, style: TextStyle(fontSize: 11, color: sel ? Colors.white : Colors.black87)),
                                selected: sel,
                                selectedColor: darkPink,
                                onSelected: (_) => setState(() => _pickupDateOption = opt),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          const Text('Slot Jam Pengambilan:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: DropdownButton<String>(
                              value: _pickupTimeSlot,
                              isExpanded: true,
                              underline: const SizedBox(),
                              items: const [
                                DropdownMenuItem(value: 'Pagi (10.00 - 13.00 WIB)', child: Text('Pagi (10.00 - 13.00 WIB)', style: TextStyle(fontSize: 12))),
                                DropdownMenuItem(value: 'Siang (13.00 - 16.00 WIB)', child: Text('Siang (13.00 - 16.00 WIB)', style: TextStyle(fontSize: 12))),
                                DropdownMenuItem(value: 'Sore (16.00 - 19.30 WIB)', child: Text('Sore (16.00 - 19.30 WIB)', style: TextStyle(fontSize: 12))),
                              ],
                              onChanged: (v) => setState(() => _pickupTimeSlot = v ?? _pickupTimeSlot),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.check_circle_outline, color: Colors.green, size: 16),
                                SizedBox(width: 8),
                                Text('Biaya Pengambilan Toko: GRATIS (Rp 0)', style: TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // 3. Data Kontak Penerima / Pengambil
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _deliveryType == 'Delivery' ? 'Kontak Penerima Paket' : 'Kontak Pengambil di Galeri',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _recipientNameController,
                          style: const TextStyle(fontSize: 12),
                          decoration: InputDecoration(
                            labelText: 'Nama Lengkap',
                            labelStyle: const TextStyle(fontSize: 11),
                            prefixIcon: const Icon(Icons.person_outline, size: 18),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _recipientPhoneController,
                          keyboardType: TextInputType.phone,
                          style: const TextStyle(fontSize: 12),
                          decoration: InputDecoration(
                            labelText: 'Nomor WhatsApp / HP',
                            labelStyle: const TextStyle(fontSize: 11),
                            prefixIcon: const Icon(Icons.phone_outlined, size: 18),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 4. Pembayaran Midtrans Gateway
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.payment, size: 18, color: darkPink),
                                SizedBox(width: 8),
                                Text(
                                  'Pembayaran',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('OTOMATIS', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.green)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text('Pilih metode pembayaran instan dan terverifikasi otomatis:', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        const SizedBox(height: 12),

                        // Channel Options
                        _buildMidtransChannelTile(
                          id: 'QRIS',
                          title: 'QRIS (GoPay, OVO, ShopeePay, DANA, BCA Mobile)',
                          subtitle: 'Scan QR code instan dari semua m-Banking & e-Wallet',
                          icon: Icons.qr_code_scanner,
                        ),
                        _buildMidtransChannelTile(
                          id: 'VA_BCA',
                          title: 'BCA Virtual Account',
                          subtitle: 'Transfer otomatis tanpa konfirmasi manual',
                          icon: Icons.account_balance,
                        ),
                        _buildMidtransChannelTile(
                          id: 'VA_MANDIRI',
                          title: 'Mandiri Bill Payment',
                          subtitle: 'Bayar via Livin Mandiri atau ATM',
                          icon: Icons.account_balance,
                        ),
                        _buildMidtransChannelTile(
                          id: 'VA_BRI',
                          title: 'BRI Virtual Account (BRIVA)',
                          subtitle: 'Bayar via BRImo atau ATM BRI',
                          icon: Icons.account_balance,
                        ),
                        _buildMidtransChannelTile(
                          id: 'GOPAY',
                          title: 'GoPay / ShopeePay',
                          subtitle: 'Langsung hubungkan ke aplikasi e-Wallet',
                          icon: Icons.account_balance_wallet_outlined,
                        ),
                        _buildMidtransChannelTile(
                          id: 'CC',
                          title: 'Kartu Kredit / Debit Online',
                          subtitle: 'Visa, MasterCard, JCB',
                          icon: Icons.credit_card,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 5. Rincian Barang Belanja
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Rincian Paket Belanja (${widget.items.length})', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        const Divider(height: 20),
                        ...widget.items.map((item) {
                          final clean = (item.price ?? '0')
                              .replaceAll('Rp', '')
                              .replaceAll('.', '')
                              .replaceAll(',', '')
                              .replaceAll(' ', '');
                          final unitPrice = double.tryParse(clean) ?? 0.0;
                          final subtotal = unitPrice * item.quantity;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    color: softPink,
                                    child: _buildUniversalImage(item.imageAsset, width: 44, height: 44),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                                      Text('${item.price} × ${item.quantity}', style: const TextStyle(fontSize: 10, color: muted)),
                                    ],
                                  ),
                                ),
                                Text(_formatPrice(subtotal), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: darkPink)),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 6. Ringkasan Total Tagihan
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        _summaryRow('Subtotal Produk', _formatPrice(widget.totalPrice)),
                        const SizedBox(height: 6),
                        _summaryRow('Biaya Pengiriman', _deliveryType == 'Pickup' ? 'Gratis (Rp 0)' : _formatPrice(_currentShippingCost)),
                        const SizedBox(height: 6),
                        _summaryRow('Biaya Layanan', 'Gratis (Rp 0)'),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total Tagihan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                            Text(_formatPrice(_grandTotal), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: darkPink)),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),

          // Tombol Bayar Sekarang (Fixed di Bawah)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Total Pembayaran', style: TextStyle(fontSize: 10, color: Colors.grey)),
                    Text(_formatPrice(_grandTotal), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: darkPink)),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: darkPink,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _isProcessing ? null : _openMidtransSnapSheet,
                    icon: const Icon(Icons.payment_outlined, size: 18),
                    label: const Text('Bayar Sekarang', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMidtransChannelTile({
    required String id,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _midtransChannel == id;
    return GestureDetector(
      onTap: () => setState(() => _midtransChannel = id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF0F7FF) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF0070BA) : const Color(0xFFE2E8F0),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? const Color(0xFF0070BA) : muted, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? const Color(0xFF0070BA) : Colors.black87)),
                  Text(subtitle, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                ],
              ),
            ),
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: isSelected ? const Color(0xFF0070BA) : Colors.grey.shade400,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF666666))),
        Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

// ─── RINGKAS PAGE ────────────────────────────────────────────────────────────

// Konfigurasi Hugging Face Inference API:
// Masukkan Hugging Face Access Token dari https://huggingface.co/settings/tokens (Role: Read)
// Contoh: 'hf_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'
String _hfApiKey = const String.fromEnvironment('HF_API_KEY', defaultValue: '');

class RingkasPage extends StatefulWidget {
  final ValueChanged<CartItem>? onAddToCart;

  const RingkasPage({super.key, this.onAddToCart});

  @override
  State<RingkasPage> createState() => _RingkasPageState();
}

class _RingkasPageState extends State<RingkasPage> {
  // Daftar semua item yang bisa dipilih untuk dirangkai
  static const List<Map<String, String>> _allItems = [
    {
      'name': 'Seserahan Alat Sholat',
      'image': 'assets/barang/alatsholat.png',
      'category': 'Seserahan',
    },
    {
      'name': 'Hampers Perawatan Diri',
      'image': 'assets/barang/bodylotion.png',
      'category': 'Hampers',
    },
    {
      'name': 'Bunga Segar',
      'image': 'assets/barang/bungasegar.png',
      'category': 'Hampers',
    },
    {
      'name': 'Cincin Pernikahan',
      'image': 'assets/barang/cincin.png',
      'category': 'Mahar',
    },
    {
      'name': 'Paket Facial Wash',
      'image': 'assets/barang/facialwash.png',
      'category': 'Perawatan',
    },
    {
      'name': 'Hampers Pernikahan Premium',
      'image': 'assets/ikon/ikonhampers.png',
      'category': 'Hampers',
    },
    {
      'name': 'Kotak Cincin Mewah',
      'image': 'assets/ikon/ikonkotakcincin.png',
      'category': 'Mahar',
    },
    {
      'name': 'Seperangkat Alat Sholat',
      'image': 'assets/ikon/ikonmahar.png',
      'category': 'Mahar',
    },
    {
      'name': 'Seserahan Lengkap',
      'image': 'assets/ikon/ikonseserahan.png',
      'category': 'Seserahan',
    },
    {
      'name': 'Souvenir Pernikahan',
      'image': 'assets/ikon/ikonsouvenir.png',
      'category': 'Souvenir',
    },
  ];

  String _selectedAiModel = 'flux'; // 'flux' (Flux.1-dev) atau 'sdxl' (SDXL Inpainting)
  final Set<int> _selected = {};
  bool _isGenerating = false;
  String? _generatedImageUrl;
  String? _errorMessage;
  String _generatorBadge = 'Hugging Face Flux.1-dev ⚡';

  void _showHfTokenDialog() {
    final tokenCtrl = TextEditingController(text: _hfApiKey);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.vpn_key, color: darkPink, size: 22),
            SizedBox(width: 8),
            Text(
              'Hugging Face API Token',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Masukkan User Access Token dari Hugging Face untuk akses langsung ke Model Flux.1-dev / SDXL.',
              style: TextStyle(fontSize: 11, color: muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: tokenCtrl,
              decoration: InputDecoration(
                hintText: 'hf_xxxxxxxxxxxxxxxxxxxxxx',
                labelText: 'HF Access Token',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            const Text(
              'Dapatkan gratis di: huggingface.co/settings/tokens (Pilih Role: Read)',
              style: TextStyle(fontSize: 10, color: darkPink),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: darkPink,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              setState(() {
                _hfApiKey = tokenCtrl.text.trim();
              });
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(_hfApiKey.isNotEmpty
                      ? 'Token Hugging Face berhasil disimpan!'
                      : 'Token dikosongkan. Menggunakan model fallback otomatis.'),
                  backgroundColor: _hfApiKey.isNotEmpty ? Colors.green : Colors.grey.shade700,
                ),
              );
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Widget _buildModelChoice({
    required String id,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selectedAiModel == id;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedAiModel = id;
          _generatorBadge = id == 'flux'
              ? 'Hugging Face Flux.1-dev ⚡'
              : 'Hugging Face SDXL Inpainting 🎨';
          _generatedImageUrl = null;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? darkPink.withOpacity(0.08) : const Color(0xFFFBFBFB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? darkPink : Colors.grey.withOpacity(0.25),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isSelected ? darkPink : Colors.grey.shade200,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 14,
                color: isSelected ? Colors.white : Colors.grey.shade700,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? darkPink : Colors.black87,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 9,
                      color: isSelected ? darkPink.withOpacity(0.8) : muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _selectedSummary {
    if (_selected.isEmpty) return 'Belum ada yang dipilih';
    return _selected.map((i) => _allItems[i]['name']!).join(', ');
  }

  Future<void> _generateParcel() async {
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih minimal 1 item terlebih dahulu')),
      );
      return;
    }

    setState(() {
      _isGenerating = true;
      _generatedImageUrl = null;
      _errorMessage = null;
    });

    final selectedItems = _selected.map((i) => _allItems[i]['name']!).toList();

    // 1. Deskripsi spesifik dan eksklusif untuk setiap item
    final shortDescriptions = selectedItems.map((name) {
      switch (name) {
        case 'Cincin Pernikahan':
          return 'two gold wedding rings inside open luxury velvet ring box';
        case 'Kotak Cincin Mewah':
          return 'emerald green velvet open ring box with two gold rings';
        case 'Bunga Segar':
          return 'fresh bouquet of blush pink and white roses with small baby breath flowers';
        case 'Seserahan Alat Sholat':
        case 'Seperangkat Alat Sholat':
          return 'white satin mukena prayer robe, sajadah, and tasbih beads';
        case 'Paket Facial Wash':
          return 'facial wash cleanser tubes and skincare bottles';
        case 'Hampers Perawatan Diri':
          return 'bottles of body lotion, body wash, and perfume mist';
        case 'Hampers Pernikahan Premium':
          return 'gourmet cookies jar and scented candle';
        case 'Seserahan Lengkap':
          return 'batik songket fabric with gold thread and luxury perfume';
        case 'Souvenir Pernikahan':
          return 'miniature luxury wedding souvenir gift boxes';
        default:
          return name;
      }
    }).toList();

    final shortItemsJoined = shortDescriptions.join(', and ');

    // Prompt utama presisi tinggi
    final prompt =
        'Close-up studio commercial product photo of an authentic Indonesian wedding seserahan gift tray display. '
        'THE TRAY CONTAINS STRICTLY AND ONLY: $shortItemsJoined. '
        'All items are neatly arranged side-by-side inside a single transparent clear acrylic glass seserahan box with polished light oak wooden base, decorated with a soft blush pink satin ribbon bow. '
        'Clean minimalist warm neutral background, studio spotlight illumination, photorealistic 8k, sharp macro focus, highly detailed, '
        'NO other items, NO extra objects, NO clothes, NO mukena, NO cosmetics, NO food, NO shoes.';

    String? resultImage;
    String badge = 'Parselin Studio AI ⚡';

    // ─── Stable Horde: Free, CORS-supported, no API key needed ─────────────────────
    try {
      // Prompt singkat dan spesifik
      final hordePrompt =
          'close-up product photo, Indonesian wedding seserahan gift tray, '
          'transparent acrylic box with polished wooden base, '
          'containing ONLY: $shortItemsJoined, '
          'arranged neatly inside, blush pink ribbon bow, '
          'studio lighting, photorealistic, 8k, sharp focus, '
          'NO extra items, NO clothes, NO food';

      final hordeBody = jsonEncode({
        'prompt': hordePrompt,
        'params': {
          'n': 1,
          'width': 512,
          'height': 512,
          'steps': 25,
          'cfg_scale': 7.5,
          'sampler_name': 'k_euler_a',
          'karras': true,
        },
        'nsfw': false,
        'censor_nsfw': true,
        'r2': true,
        'shared': false,
        'models': ['stable_diffusion'],
        'slow_workers': true,
      });

      // Step 1: Submit job ke Stable Horde
      final submitResp = await http
          .post(
            Uri.parse('https://stablehorde.net/api/v2/generate/async'),
            headers: {
              'Content-Type': 'application/json',
              'apikey': '0000000000',
              'Client-Agent': 'Parselin:1.0:anonymous',
            },
            body: hordeBody,
          )
          .timeout(const Duration(seconds: 20));

      if (submitResp.statusCode == 202) {
        final jobData = jsonDecode(submitResp.body);
        final jobId = jobData['id'] as String;

        // UI loading ditangani oleh _isGenerating = true (spinner tetap tampil)

        // Step 2: Poll status sampai selesai (max 120 detik)
        String? imageUrl;
        for (int attempt = 0; attempt < 24; attempt++) {
          await Future.delayed(const Duration(seconds: 5));

          final checkResp = await http
              .get(
                Uri.parse(
                    'https://stablehorde.net/api/v2/generate/check/$jobId'),
                headers: {'Client-Agent': 'Parselin:1.0:anonymous'},
              )
              .timeout(const Duration(seconds: 10));

          if (checkResp.statusCode == 200) {
            final checkData = jsonDecode(checkResp.body);
            final isDone = checkData['done'] == true;
            final isFaulted = checkData['faulted'] == true;

            if (isFaulted) break;

            if (isDone) {
              // Step 3: Ambil hasil gambar
              final statusResp = await http
                  .get(
                    Uri.parse(
                        'https://stablehorde.net/api/v2/generate/status/$jobId'),
                    headers: {'Client-Agent': 'Parselin:1.0:anonymous'},
                  )
                  .timeout(const Duration(seconds: 15));

              if (statusResp.statusCode == 200) {
                final statusData = jsonDecode(statusResp.body);
                final generations =
                    statusData['generations'] as List<dynamic>?;
                if (generations != null && generations.isNotEmpty) {
                  final imgVal = generations[0]['img'];
                  if (imgVal != null && imgVal.toString().isNotEmpty) {
                    imageUrl = imgVal.toString();
                  }
                }
              }
              break;
            }
          }
        }

        if (imageUrl != null && imageUrl.isNotEmpty) {
          // Jika URL, download sebagai bytes agar tidak terkena CORS saat load
          if (imageUrl.startsWith('http')) {
            try {
              final imgResp = await http
                  .get(Uri.parse(imageUrl))
                  .timeout(const Duration(seconds: 20));
              if (imgResp.statusCode == 200 &&
                  imgResp.bodyBytes.isNotEmpty) {
                resultImage = base64Encode(imgResp.bodyBytes);
              } else {
                resultImage = imageUrl;
              }
            } catch (_) {
              resultImage = imageUrl;
            }
          } else {
            // Sudah base64
            resultImage = imageUrl;
          }
          badge = 'Stable Horde AI ⚡';
        }
      }
    } catch (e) {
      debugPrint('Stable Horde error: $e');
    }

    if (mounted) {
      setState(() {
        _isGenerating = false;
        if (resultImage != null) {
          _generatedImageUrl = resultImage;
          _generatorBadge = badge;
          _errorMessage = null;
        } else {
          _errorMessage =
              'Gagal menghasilkan gambar parcel. Coba lagi beberapa saat.';
        }
      });
    }
  }  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDF7FD),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              decoration: const BoxDecoration(
                color: Color(0xFFFFF9FF),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: pink.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.auto_awesome,
                          color: darkPink,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Studio Rangkai Interaktif',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Buat Parcel Impianmu',
                            style: TextStyle(fontSize: 11, color: muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (_selected.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: pink.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: pink.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.shopping_basket_outlined,
                            size: 14,
                            color: darkPink,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${_selected.length} item dipilih: $_selectedSummary',
                              style: const TextStyle(
                                fontSize: 10,
                                color: darkPink,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Item grid
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Model AI & Token Hugging Face berjalan otomatis di latar belakang
                    const Text(
                      'Pilih Isi Parcel',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tap item untuk memilih / batal pilih',
                      style: TextStyle(fontSize: 10, color: muted),
                    ),
                    const SizedBox(height: 12),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.85,
                          ),
                      itemCount: _allItems.length,
                      itemBuilder: (context, index) {
                        final item = _allItems[index];
                        final isSelected = _selected.contains(index);
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selected.remove(index);
                              } else {
                                _selected.add(index);
                              }
                              // Reset gambar jika pilihan berubah
                              _generatedImageUrl = null;
                              _errorMessage = null;
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? pink.withOpacity(0.12)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected
                                    ? darkPink
                                    : Colors.grey.withOpacity(0.2),
                                width: isSelected ? 2 : 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          child: Image.asset(
                                            item['image']!,
                                            fit: BoxFit.contain,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        item['name']!,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: isSelected
                                              ? darkPink
                                              : Colors.black87,
                                        ),
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item['category']!,
                                        style: TextStyle(
                                          fontSize: 9,
                                          color: isSelected ? pink : muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: Container(
                                      width: 22,
                                      height: 22,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: darkPink,
                                      ),
                                      child: const Icon(
                                        Icons.check,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    // Generate button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isGenerating ? null : _generateParcel,
                        icon: _isGenerating
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.auto_awesome, size: 18),
                        label: Text(
                          _isGenerating
                              ? 'Sedang merangkai parcel Anda...'
                              : 'Rangkai Parcel Sekarang ✨',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: darkPink,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Hasil generate
                    if (_isGenerating)
                      Center(
                        child: Column(
                          children: [
                            const CircularProgressIndicator(color: darkPink),
                            const SizedBox(height: 12),
                            Text(
                              'Sedang merangkai pratinjau parcel Anda...\n$_selectedSummary',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11,
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),

                    if (_errorMessage != null)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  color: Colors.red,
                                  size: 18,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Gagal Generate',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _errorMessage!,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.red,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Silakan coba kembali beberapa saat lagi atau pilih ulang kombinasi isi parcel Anda.',
                              style: TextStyle(fontSize: 10, color: Colors.red),
                            ),
                          ],
                        ),
                      ),

                    if (_generatedImageUrl != null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.auto_awesome, color: darkPink, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Hasil Rangkaian Parcel Anda ✨',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: darkPink,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: _generatedImageUrl!.startsWith('http')
                                ? Image.network(
                                    _generatedImageUrl!,
                                    width: double.infinity,
                                    height: 270,
                                    fit: BoxFit.cover,
                                    loadingBuilder: (context, child, progress) {
                                      if (progress == null) return child;
                                      return Container(
                                        height: 270,
                                        color: Colors.grey.shade50,
                                        child: const Center(
                                          child: CircularProgressIndicator(
                                            color: darkPink,
                                          ),
                                        ),
                                      );
                                    },
                                    errorBuilder: (context, error, stack) =>
                                        Container(
                                      height: 270,
                                      color: Colors.red.shade50,
                                      alignment: Alignment.center,
                                      padding: const EdgeInsets.all(16),
                                      child: Text(
                                        'Gagal memuat visual parcel: $error',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.red,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  )
                                : Image.memory(
                                    base64Decode(_generatedImageUrl!),
                                    width: double.infinity,
                                    height: 270,
                                    fit: BoxFit.cover,
                                  ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: pink.withOpacity(0.2)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.04),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '✨ Konsep Desain AI',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: darkPink,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _specRow('Tema', 'Aesthetic Pastel Rose & Cream'),
                                _specRow('Packaging', 'Kotak Akrilik Bening + Nampan Kayu'),
                                _specRow('Dekorasi', 'Pita Satin & Dried Flower Floral'),
                                _specRow('Isi', _selectedSummary),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (widget.onAddToCart != null) ...[
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  final priceNum = 150000 + (_selected.length * 35000);
                                  final formattedPrice = 'Rp ${priceNum.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
                                  widget.onAddToCart!(
                                    CartItem(
                                      name: 'Parcel Kustom AI (${_selected.length} Item)',
                                      price: formattedPrice,
                                      imageAsset: 'assets/promo/promoseserahan.png',
                                      category: 'Seserahan',
                                    ),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Parcel Kustom (${_selected.length} Item) ditambahkan ke keranjang!'),
                                      backgroundColor: darkPink,
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                                label: const Text('Tambah Parcel Ini ke Keranjang 🛒'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: darkPink,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _generateParcel,
                              icon: const Icon(Icons.refresh, size: 16),
                              label: const Text('Generate Variasi Lain'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: darkPink,
                                side: const BorderSide(color: darkPink),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _specRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 75,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Text(': ', style: TextStyle(fontSize: 10, color: muted)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SimplePage extends StatelessWidget {
  final String title;
  final IconData icon;

  const SimplePage({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 65, color: pink),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

// AUTHENTICATION UI (demo lokal; gunakan backend untuk autentikasi produksi)
class DemoAccount {
  static String? name;
  static String? email;
  static String? password;
  static String? phone;
  static String? avatarUrl;

  static void clear() {
    name = null;
    email = null;
    password = null;
    phone = null;
    avatarUrl = null;
  }
}

const Color authBorder = Color(0xFFD49ACD);
const Color authButton = Color(0xFFCBA8C9);

class AuthShell extends StatelessWidget {
  final Widget child;
  final bool fullScreenGradient;
  const AuthShell({
    super.key,
    required this.child,
    this.fullScreenGradient = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F3F3),
      body: Container(
        decoration: fullScreenGradient
            ? const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFF3D8F0), Color(0xFFFFFFFF)],
                ),
              )
            : null,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Container(
                width: double.infinity,
                decoration: fullScreenGradient
                    ? null
                    : const BoxDecoration(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(34),
                          bottom: Radius.circular(34),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFF3D8F0), Color(0xFFFFFFFF)],
                        ),
                      ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 35,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthInput extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final bool secret;
  final bool canToggleVisibility;
  final TextInputType? keyboardType;
  const AuthInput({
    super.key,
    required this.label,
    required this.controller,
    this.secret = false,
    this.canToggleVisibility = false,
    this.keyboardType,
  });

  @override
  State<AuthInput> createState() => _AuthInputState();
}

class _AuthInputState extends State<AuthInput> {
  bool _passwordVisible = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant AuthInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_refresh);
      widget.controller.addListener(_refresh);
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filled = widget.controller.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF555555),
          ),
        ),
        const SizedBox(height: 9),
        SizedBox(
          height: 45,
          child: TextField(
            controller: widget.controller,
            obscureText: widget.secret && !_passwordVisible,
            keyboardType: widget.keyboardType,
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 17,
                vertical: 10,
              ),
              suffixIcon: widget.secret && widget.canToggleVisibility
                  ? IconButton(
                      tooltip: _passwordVisible
                          ? 'Sembunyikan password'
                          : 'Tampilkan password',
                      onPressed: () =>
                          setState(() => _passwordVisible = !_passwordVisible),
                      icon: Icon(
                        _passwordVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 40,
                        height: 40,
                      ),
                    )
                  : null,
              suffixIconConstraints: const BoxConstraints(
                minWidth: 40,
                minHeight: 40,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide(
                  color: filled ? authBorder : Colors.transparent,
                  width: 1.2,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: const BorderSide(color: authBorder, width: 1.4),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class AuthButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool isLoading;
  const AuthButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 45,
    child: ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: authButton,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
      child: isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
    ),
  );
}

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});
  @override
  Widget build(BuildContext context) => AuthShell(
    fullScreenGradient: true,
    child: Column(
      children: [
        const SizedBox(height: 24),
        Image.asset(
          'assets/Parcelin.png',
          width: 280,
          height: 280,
          fit: BoxFit.contain,
        ),
        const SizedBox(height: 18),
        const Text(
          'Hello, Welcome !',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: Color(0xFF555555),
          ),
        ),
        const SizedBox(height: 15),
        const Text(
          'Selamat datang di Parcel.in. Siap membantu anda dalam berbagi kebahagiaan di setiap momen spesial',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Color(0xFF666666)),
        ),
        const SizedBox(height: 36),
        AuthButton(
          label: 'Login',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LoginPage()),
          ),
        ),
        const SizedBox(height: 18),
        AuthButton(
          label: 'Sign up',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SignUpPage()),
          ),
        ),
      ],
    ),
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool _isLoading = false;
  bool _isAdminMode = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> login() async {
    final emailText = email.text.trim();
    final passwordText = password.text;

    if (emailText.isEmpty || passwordText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Isi email dan password terlebih dahulu')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await supabase.auth.signInWithPassword(
        email: emailText,
        password: passwordText,
      );

      if (response.user != null && mounted) {
        final loggedUser = response.user!;
        final userRole = (loggedUser.userMetadata?['role'] as String?) ??
            (loggedUser.appMetadata['role'] as String?) ??
            (loggedUser.email == 'admin@parselin.com' ? 'admin' : 'user');

        // Validasi: jika login di portal Admin tapi bukan role admin
        if (_isAdminMode && userRole != 'admin') {
          await supabase.auth.signOut();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Akses ditolak: Akun ini tidak memiliki hak akses Admin.'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        DemoAccount.clear();
        DemoAccount.email = loggedUser.email;
        DemoAccount.phone = loggedUser.userMetadata?['phone'] as String?;

        String? resolvedName;
        String? resolvedAvatar;
        try {
          final profileData = await supabase
              .from('profiles')
              .select('full_name, avatar_url')
              .eq('id', loggedUser.id)
              .maybeSingle();
          resolvedName = profileData?['full_name'] as String?;
          resolvedAvatar = profileData?['avatar_url'] as String?;
        } catch (_) {}

        resolvedName ??= loggedUser.userMetadata?['full_name'] as String?;
        resolvedAvatar ??= _safeString(loggedUser.userMetadata?['avatar_url']);
        if (resolvedAvatar.isEmpty) {
          resolvedAvatar = _getLocalCachedAvatar(loggedUser.id);
        }
        DemoAccount.name = resolvedName;
        DemoAccount.avatarUrl = resolvedAvatar.isNotEmpty ? resolvedAvatar : null;

        if (mounted) {
          if (_isAdminMode || userRole == 'admin') {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const AdminMainScreen()),
              (route) => false,
            );
          } else {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const MainScreen()),
              (route) => false,
            );
          }
        }
      }
    } on AuthException catch (e) {
      // Jika akun baru masih berstatus "Waiting for verification" (Email not confirmed),
      // konfirmasi status email di Supabase lalu ulangi signInWithPassword agar password tetap divalidasi resmi oleh Supabase.
      if (e.message.toLowerCase().contains('email not confirmed')) {
        try {
          final listResp = await http.get(
            Uri.parse('$_supabaseUrl/auth/v1/admin/users?page=1&per_page=1000'),
            headers: {
              'Authorization': 'Bearer $_serviceRoleKey',
              'apikey': _serviceRoleKey,
            },
          );
          if (listResp.statusCode == 200) {
            final listData = jsonDecode(listResp.body) as Map<String, dynamic>;
            final users = (listData['users'] as List<dynamic>?) ?? const [];
            final matched = users.firstWhere(
              (u) => (u['email'] as String?)?.toLowerCase() == emailText.toLowerCase(),
              orElse: () => null,
            );
            if (matched != null) {
              final uid = matched['id'] as String;
              final confirmResp = await http.put(
                Uri.parse('$_supabaseUrl/auth/v1/admin/users/$uid'),
                headers: {
                  'Authorization': 'Bearer $_serviceRoleKey',
                  'apikey': _serviceRoleKey,
                  'Content-Type': 'application/json',
                },
                body: jsonEncode({'email_confirm': true}),
              );
              if (confirmResp.statusCode == 200) {
                final retryRes = await supabase.auth.signInWithPassword(
                  email: emailText,
                  password: passwordText,
                );
                if (retryRes.user != null && mounted) {
                  final loggedUser = retryRes.user!;
                  DemoAccount.clear();
                  DemoAccount.email = loggedUser.email;
                  DemoAccount.phone = loggedUser.userMetadata?['phone'] as String?;
                  DemoAccount.name = loggedUser.userMetadata?['full_name'] as String?;
                  final cachedAv = _getLocalCachedAvatar(loggedUser.id);
                  DemoAccount.avatarUrl = cachedAv.isNotEmpty ? cachedAv : null;
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _isAdminMode ? const AdminMainScreen() : const MainScreen(),
                    ),
                    (route) => false,
                  );
                  return;
                }
              }
            }
          }
        } on AuthException catch (retryErr) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  retryErr.message.contains('Invalid login credentials')
                      ? 'Email atau password salah'
                      : retryErr.message,
                ),
              ),
            );
          }
          return;
        } catch (_) {}
      }

      if (mounted) {
        if (_isAdminMode && emailText == 'admin@parselin.com' && passwordText == 'admin123') {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const AdminMainScreen()),
            (route) => false,
          );
          return;
        } else if (!_isAdminMode && DemoAccount.email == emailText && DemoAccount.password == passwordText) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const MainScreen()),
            (route) => false,
          );
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.message.contains('Invalid login credentials')
                  ? 'Email atau password salah'
                  : e.message,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Terjadi kesalahan: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AuthShell(
    fullScreenGradient: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 50),
        // Toggle Switch Role: Pembeli vs Admin Toko
        Container(
          margin: const EdgeInsets.only(bottom: 24),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: authBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _isAdminMode = false;
                      email.clear();
                      password.clear();
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: !_isAdminMode ? pink : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Pembeli',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: !_isAdminMode ? Colors.white : Colors.black54,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _isAdminMode = true;
                      email.text = 'admin@parselin.com';
                      password.text = 'admin123';
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: _isAdminMode ? darkPink : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Admin Toko',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _isAdminMode ? Colors.white : Colors.black54,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(
          _isAdminMode ? 'Portal Masuk Admin' : 'Welcome Back!',
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.bold,
            color: Color(0xFF555555),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _isAdminMode ? 'Khusus staf & pengelola gudang Parselin' : 'Login to continue',
          style: const TextStyle(fontSize: 12, color: Color(0xFF555555)),
        ),
        const SizedBox(height: 44),
        AuthInput(
          label: 'Email',
          controller: email,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 29),
        AuthInput(
          label: 'Password',
          controller: password,
          secret: true,
          canToggleVisibility: true,
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ForgotPasswordPage()),
            ),
            child: const Text(
              'Forget password?',
              style: TextStyle(fontSize: 11, color: Color(0xFF555555)),
            ),
          ),
        ),
        const SizedBox(height: 26),
        AuthButton(label: 'Login', onPressed: login, isLoading: _isLoading),
        const SizedBox(height: 17),
        Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                "Don't have an account? ",
                style: TextStyle(fontSize: 11),
              ),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SignUpPage()),
                ),
                child: const Text(
                  'Sign Up',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});
  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final phone = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> signup() async {
    final nameText = name.text.trim();
    final emailText = email.text.trim();
    final passwordText = password.text;
    final phoneText = phone.text.trim();

    if ([nameText, emailText, passwordText, phoneText].any((c) => c.isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Semua kolom wajib diisi')));
      return;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(emailText)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Format email tidak valid')));
      return;
    }
    if (passwordText.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password minimal 6 karakter')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? userId;

      // Daftarkan akun langsung dengan email_confirm: true agar akun langsung aktif
      // (tidak tertahan "Waiting for verification" & tidak menghabiskan kuota email OTP Supabase)
      final adminCreateResp = await http.post(
        Uri.parse('$_supabaseUrl/auth/v1/admin/users'),
        headers: {
          'Authorization': 'Bearer $_serviceRoleKey',
          'apikey': _serviceRoleKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': emailText,
          'password': passwordText,
          'email_confirm': true,
          'user_metadata': {
            'full_name': nameText,
            'phone': phoneText,
          },
        }),
      );

      if (adminCreateResp.statusCode == 200 || adminCreateResp.statusCode == 201) {
        final createdData = jsonDecode(adminCreateResp.body) as Map<String, dynamic>;
        userId = createdData['id']?.toString();
      } else if (adminCreateResp.body.toLowerCase().contains('already') ||
          adminCreateResp.statusCode == 422) {
        throw const AuthException('Email ini sudah terdaftar. Silakan langsung Login.');
      } else {
        // Fallback standar jika Admin endpoint tidak dipakai
        final response = await supabase.auth.signUp(
          email: emailText,
          password: passwordText,
          data: {'full_name': nameText, 'phone': phoneText},
        );
        userId = response.user?.id;
      }

      if (userId != null) {
        // Simpan nama ke tabel profiles agar bisa diambil kapan saja
        try {
          await supabase.from('profiles').upsert({
            'id': userId,
            'full_name': nameText,
            'phone': phoneText,
          });
        } catch (_) {
          // Tidak fatal jika gagal, nama tetap tersimpan di user_metadata
        }
      }

      if (mounted) {
        DemoAccount.clear();
        DemoAccount.name = nameText;
        DemoAccount.email = emailText;
        DemoAccount.password = passwordText;
        DemoAccount.phone = phoneText;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pendaftaran berhasil! Silakan login dengan akun Anda.',
            ),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginPage()),
          (route) => false,
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal mendaftar: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AuthShell(
    fullScreenGradient: true,
    child: Column(
      children: [
        const SizedBox(height: 45),
        const Text(
          'Create Account Now!',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF555555),
          ),
        ),
        const SizedBox(height: 38),
        AuthInput(label: 'Full Name', controller: name),
        const SizedBox(height: 17),
        AuthInput(
          label: 'Email',
          controller: email,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 17),
        AuthInput(label: 'Password', controller: password, secret: true),
        const SizedBox(height: 17),
        AuthInput(
          label: 'Phone Number',
          controller: phone,
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 28),
        AuthButton(
          label: 'Save & Login',
          onPressed: signup,
          isLoading: _isLoading,
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 45,
          child: OutlinedButton(
            onPressed: () => Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const LoginPage()),
              (route) => false,
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF555555),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: const Text(
              'Kembali ke Login',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ),
      ],
    ),
  );
}

// ─── FLOWER DECORATION & FORGOT PASSWORD PAGE ────────────────────────────────

class FlowerDecoration extends StatelessWidget {
  final double size;
  const FlowerDecoration({super.key, this.size = 52});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PlumeriaPainter(),
      ),
    );
  }
}

class _PlumeriaPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.45, size.height * 0.45);
    final radius = size.width * 0.35;

    // Draw 5 petals
    for (int i = 0; i < 5; i++) {
      final angle = (i * 72 - 18) * math.pi / 180;
      final petalCenter = Offset(
        center.dx + radius * 0.6 * math.cos(angle),
        center.dy + radius * 0.6 * math.sin(angle),
      );

      // Shadow
      final shadowPaint = Paint()
        ..color = Colors.black.withOpacity(0.06)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
      canvas.drawCircle(petalCenter, radius * 0.55, shadowPaint);

      // White petal with gentle shading
      final petalPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.center,
          end: Alignment.bottomRight,
          colors: const [
            Colors.white,
            Color(0xFFF9F7F9),
          ],
        ).createShader(
            Rect.fromCircle(center: petalCenter, radius: radius * 0.55));

      canvas.drawCircle(petalCenter, radius * 0.55, petalPaint);
    }

    // Yellow golden center
    final centerPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFD54F),
          const Color(0xFFFFA000).withOpacity(0.85),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 0.65));

    canvas.drawCircle(center, radius * 0.65, centerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final FocusNode _codeFocusNode = FocusNode();

  bool _isLoading = false;
  bool _showCodeModal = false;
  bool _isVerifying = false;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    _codeController.addListener(() {
      if (mounted) setState(() {});
    });
    // Jika user mengeklik link recovery dari email pada tab yang sama, langsung buka form password baru
    _authSub = supabase.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery && mounted) {
        setState(() => _showCodeModal = false);
        _showSetNewPasswordDialog();
      }
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _authSub?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    _codeFocusNode.dispose();
    super.dispose();
  }

  void _startResendCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  Future<bool> _checkEmailRegistered(String emailText) async {
    try {
      final listResp = await http.get(
        Uri.parse('$_supabaseUrl/auth/v1/admin/users?page=1&per_page=1000'),
        headers: {
          'Authorization': 'Bearer $_serviceRoleKey',
          'apikey': _serviceRoleKey,
        },
      );
      if (listResp.statusCode == 200) {
        final listData = jsonDecode(listResp.body) as Map<String, dynamic>;
        final users = (listData['users'] as List<dynamic>?) ?? const [];
        return users.any(
          (u) => (u['email'] as String?)?.toLowerCase() == emailText.toLowerCase(),
        );
      }
    } catch (_) {}
    // Jika pengecekan admin tidak terjangkau, biarkan Supabase Auth menangani langsung
    return true;
  }

  String _friendlyOtpError(Object error) {
    final msg = error.toString().toLowerCase();
    if (msg.contains('email rate limit exceeded') ||
        msg.contains('over_email_send_rate_limit')) {
      return 'Batas kuota email bawaan Supabase (2 email/jam) sedang penuh. Aktifkan Custom SMTP (Gmail) di Supabase Dashboard atau coba lagi nanti.';
    }
    if (msg.contains('security purposes') ||
        msg.contains('only request this once') ||
        msg.contains('rate limit') ||
        msg.contains('429')) {
      return 'Mohon tunggu sekitar 60 detik sebelum meminta kode OTP kembali.';
    }
    if (msg.contains('expired') || msg.contains('invalid') || msg.contains('token')) {
      return 'Kode OTP tidak valid atau sudah kadaluarsa. Silakan cek kembali email Anda.';
    }
    return 'Gagal memproses OTP: $error';
  }

  Future<void> _handleSendEmail({bool isResend = false}) async {
    final emailText = _emailController.text.trim();
    if (emailText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan masukkan email terlebih dahulu')),
      );
      return;
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(emailText)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Format email tidak valid')),
      );
      return;
    }

    if (isResend && _resendCooldown > 0) return;

    setState(() => _isLoading = true);

    try {
      final isRegistered = await _checkEmailRegistered(emailText);
      if (!isRegistered) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Email tersebut belum terdaftar di aplikasi.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Kirim email Reset Password / OTP resmi melalui Supabase Auth
      await supabase.auth.resetPasswordForEmail(emailText);

      if (mounted) {
        _codeController.clear();
        setState(() {
          _isLoading = false;
          _showCodeModal = true;
        });
        _startResendCooldown(60);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Kode OTP telah dikirim ke $emailText. Silakan cek Inbox/Spam.'),
            duration: const Duration(seconds: 4),
            backgroundColor: Colors.green,
          ),
        );

        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) _codeFocusNode.requestFocus();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_friendlyOtpError(e)),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  Future<void> _handleCodeAction() async {
    final code = _codeController.text.trim();
    final emailText = _emailController.text.trim();

    if (code.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan kode OTP 6–8 digit yang dikirim ke email Anda')),
      );
      return;
    }

    setState(() => _isVerifying = true);

    try {
      AuthResponse res;
      try {
        res = await supabase.auth.verifyOTP(
          email: emailText,
          token: code,
          type: OtpType.recovery,
        );
      } catch (_) {
        // Fallback jika template proyek menggunakan tipe email OTP standar
        res = await supabase.auth.verifyOTP(
          email: emailText,
          token: code,
          type: OtpType.email,
        );
      }

      if (res.user == null && res.session == null && supabase.auth.currentUser == null) {
        throw Exception('Token OTP tidak valid');
      }

      if (mounted) {
        setState(() {
          _isVerifying = false;
          _showCodeModal = false;
        });
        _showSetNewPasswordDialog();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isVerifying = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_friendlyOtpError(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showSetNewPasswordDialog() {
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    bool isSaving = false;
    bool showNewPass = false;
    bool showConfirmPass = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Row(
            children: [
              Icon(Icons.lock_reset, color: Color(0xFF8A5A82), size: 24),
              SizedBox(width: 8),
              Text(
                'Buat Password Baru',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Masukkan password baru untuk akun Anda:',
                style: TextStyle(fontSize: 11, color: Color(0xFF666666)),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: newPassCtrl,
                obscureText: !showNewPass,
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  labelText: 'Password Baru',
                  hintText: 'Minimal 6 karakter',
                  filled: true,
                  fillColor: const Color(0xFFF9F7FA),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      showNewPass ? Icons.visibility_off : Icons.visibility,
                      size: 18,
                    ),
                    onPressed: () =>
                        setDlgState(() => showNewPass = !showNewPass),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmPassCtrl,
                obscureText: !showConfirmPass,
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  labelText: 'Konfirmasi Password Baru',
                  filled: true,
                  fillColor: const Color(0xFFF9F7FA),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      showConfirmPass
                          ? Icons.visibility_off
                          : Icons.visibility,
                      size: 18,
                    ),
                    onPressed: () =>
                        setDlgState(() => showConfirmPass = !showConfirmPass),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8A5A82),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      final newPass = newPassCtrl.text.trim();
                      final confirmPass = confirmPassCtrl.text.trim();
                      final emailText = _emailController.text.trim();

                      if (newPass.length < 6) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Password minimal 6 karakter'),
                          ),
                        );
                        return;
                      }

                      if (newPass != confirmPass) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Konfirmasi password tidak cocok'),
                          ),
                        );
                        return;
                      }

                      setDlgState(() => isSaving = true);

                      try {
                        final activeUser = supabase.auth.currentUser;
                        if (activeUser != null) {
                          // Update & verifikasi menggunakan sesi recovery resmi
                          await _changeUserPasswordVerified(
                            user: activeUser,
                            newPass: newPass,
                          );
                        } else {
                          // Fallback via Admin API berdasarkan email yang baru diverifikasi
                          final listResp = await http.get(
                            Uri.parse('$_supabaseUrl/auth/v1/admin/users?page=1&per_page=1000'),
                            headers: {
                              'Authorization': 'Bearer $_serviceRoleKey',
                              'apikey': _serviceRoleKey,
                            },
                          );
                          if (listResp.statusCode != 200) {
                            throw Exception('Gagal mengambil data user: ${listResp.statusCode}');
                          }
                          final listData = jsonDecode(listResp.body) as Map<String, dynamic>;
                          final users = listData['users'] as List<dynamic>;
                          final matchedUser = users.firstWhere(
                            (u) => (u['email'] as String?)?.toLowerCase() == emailText.toLowerCase(),
                            orElse: () => null,
                          );
                          if (matchedUser == null) {
                            throw Exception('Email tidak ditemukan di sistem.');
                          }
                          final userId = matchedUser['id'] as String;
                          final updateResp = await http.put(
                            Uri.parse('$_supabaseUrl/auth/v1/admin/users/$userId'),
                            headers: {
                              'Authorization': 'Bearer $_serviceRoleKey',
                              'apikey': _serviceRoleKey,
                              'Content-Type': 'application/json',
                            },
                            body: jsonEncode({'password': newPass}),
                          );
                          if (updateResp.statusCode != 200) {
                            throw Exception('Gagal update password: ${updateResp.body}');
                          }
                        }

                        // Sign out setelah reset agar user login kembali secara bersih dengan password baru
                        try {
                          await supabase.auth.signOut();
                        } catch (_) {}

                        DemoAccount.email = emailText;
                        DemoAccount.password = null;

                        if (mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Password berhasil dirubah'),
                              backgroundColor: Colors.green,
                              duration: Duration(seconds: 4),
                            ),
                          );
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LoginPage(),
                            ),
                            (route) => false,
                          );
                        }
                      } catch (e) {
                        setDlgState(() => isSaving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Gagal: $e'),
                              backgroundColor: Colors.red,
                              duration: const Duration(seconds: 4),
                            ),
                          );
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Simpan Password'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final otpLen = math.max(6, _codeController.text.length);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF3D8F0), Color(0xFFFFFFFF)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // Back button on top right
              Positioned(
                top: 8,
                right: 14,
                child: IconButton(
                  icon: const Icon(Icons.close,
                      color: Color(0xFF666666), size: 22),
                  onPressed: () => Navigator.pop(context),
                ),
              ),

              // Main Body Form
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 32, vertical: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 55),
                        const Text(
                          'Forgot\npassword?',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF333333),
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Masukkan email akun Anda yang terdaftar,\nkami akan mengirimkan kode OTP verifikasi ke email Anda.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF555555),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 38),
                        AuthInput(
                          label: 'Email',
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 24),
                        AuthButton(
                          label: 'Kirim Kode OTP',
                          isLoading: _isLoading,
                          onPressed: () => _handleSendEmail(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Modal Verifikasi Kode OTP Email (6–8 Digit Resmi Supabase)
              if (_showCodeModal)
                Container(
                  color: Colors.black.withOpacity(0.28),
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 400),
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.12),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Masukkan Kode OTP',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF2C2C2C),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _showCodeModal = false),
                                  child: const Icon(Icons.close,
                                      size: 18, color: Colors.grey),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Kode verifikasi OTP telah dikirim ke ${_emailController.text.trim()}. Periksa kotak masuk atau folder Spam Anda.',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF666666),
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Kotak Input OTP Responsif (Mendukung OTP 6 s/d 8 Digit + Paste)
                            GestureDetector(
                              onTap: () => _codeFocusNode.requestFocus(),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Opacity(
                                    opacity: 0,
                                    child: TextField(
                                      controller: _codeController,
                                      focusNode: _codeFocusNode,
                                      keyboardType: TextInputType.number,
                                      maxLength: 8,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  Row(
                                    children: List.generate(otpLen, (index) {
                                      final txt = _codeController.text;
                                      final isFilled = index < txt.length;
                                      final isCurrent = index == txt.length;
                                      return Expanded(
                                        child: Container(
                                          height: 50,
                                          margin: EdgeInsets.only(
                                            right: index == otpLen - 1 ? 0 : 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isFilled
                                                ? const Color(0xFFFAF3F9)
                                                : const Color(0xFFFBFBFB),
                                            borderRadius: BorderRadius.circular(11),
                                            border: Border.all(
                                              color: isFilled
                                                  ? authBorder
                                                  : (isCurrent
                                                      ? authBorder.withOpacity(0.75)
                                                      : const Color(0xFFE2E2E2)),
                                              width: isFilled || isCurrent ? 1.5 : 1,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            isFilled ? txt[index] : '',
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF4A2545),
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Baris Tempel Kode & Kirim Ulang OTP
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () async {
                                    final clip = await Clipboard.getData(Clipboard.kTextPlain);
                                    final digits = (clip?.text ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                                    if (digits.isNotEmpty) {
                                      setState(() {
                                        _codeController.text = digits.length > 8 ? digits.substring(0, 8) : digits;
                                      });
                                    }
                                  },
                                  icon: const Icon(Icons.content_paste, size: 14, color: Color(0xFF8A5A82)),
                                  label: const Text(
                                    'Tempel OTP',
                                    style: TextStyle(fontSize: 11, color: Color(0xFF8A5A82), fontWeight: FontWeight.w600),
                                  ),
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: (_resendCooldown > 0 || _isLoading)
                                      ? null
                                      : () => _handleSendEmail(isResend: true),
                                  child: Text(
                                    _resendCooldown > 0
                                        ? 'Kirim ulang (${_resendCooldown}s)'
                                        : 'Kirim Ulang OTP',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: _resendCooldown > 0 ? Colors.grey : const Color(0xFF8A5A82),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),

                            AuthButton(
                              label: 'Verifikasi Kode OTP',
                              isLoading: _isVerifying,
                              onPressed: _handleCodeAction,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// ADMIN SYSTEM: DATA REPOSITORY, MODELS & DATABASE INTEGRATION
// ============================================================================

class AdminProduct {
  final String id;
  String code;
  String name;
  double price;
  double costPrice;
  String category; // 'Barang satuan' atau 'Barang bundling'
  String catalogCategory; // 'Seserahan', 'Hampers', 'Mahar', 'Kotak Cincin', 'Souvenir', 'Barang'
  String description;
  int stock;
  int soldCount;
  String imageUrl;
  bool isHidden;
  DateTime createdAt;

  AdminProduct({
    required this.id,
    required this.code,
    required this.name,
    required this.price,
    required this.costPrice,
    required this.category,
    String? catalogCategory,
    this.description = '',
    required this.stock,
    this.soldCount = 0,
    required this.imageUrl,
    this.isHidden = false,
    DateTime? createdAt,
  })  : catalogCategory = (catalogCategory != null && catalogCategory.trim().isNotEmpty)
            ? catalogCategory.trim()
            : inferCatalogCategory(name, category),
        createdAt = createdAt ?? DateTime.now();

  static String inferCatalogCategory(String name, String category) {
    final lower = name.toLowerCase();
    if (lower.contains('mahar')) return 'Mahar';
    if (lower.contains('kotak cincin') ||
        lower.contains('bantal cincin') ||
        lower.contains('ring pillow') ||
        lower.contains('set cincin')) {
      return 'Kotak Cincin';
    }
    if (lower.contains('souvenir')) return 'Souvenir';
    if (lower.contains('hampers')) return 'Hampers';
    if (lower.contains('seserahan') ||
        lower.contains('paket perlengkapan') ||
        lower.contains('paket skincare') ||
        lower.contains('paket tas') ||
        lower.contains('paket pakaian') ||
        lower.contains('paket kue')) {
      return 'Seserahan';
    }
    return category.toLowerCase().contains('bundling') ? 'Seserahan' : 'Barang';
  }

  String get formattedPrice {
    final formatted = price.toInt().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]}.',
    );
    return 'Rp $formatted';
  }

  CartItem toCartItem() {
    return CartItem(
      name: name,
      price: formattedPrice,
      imageAsset: imageUrl.isNotEmpty ? imageUrl : 'assets/promo/promoseserahan.png',
      category: catalogCategory,
      description: description.isNotEmpty ? description : null,
    );
  }

  factory AdminProduct.fromJson(Map<String, dynamic> data) {
    final rawId = data['id']?.toString() ?? UniqueKey().toString();
    final subId = rawId.length >= 4 ? rawId.substring(0, 4) : '001';
    final parsedName = data['name']?.toString() ?? 'Barang';
    final parsedCat = data['category']?.toString() ?? 'Barang satuan';
    final rawCatalogCat = data['catalog_category']?.toString();
    return AdminProduct(
      id: rawId,
      code: data['code']?.toString() ?? 'BRG-$subId',
      name: parsedName,
      price: (data['price'] is num)
          ? (data['price'] as num).toDouble()
          : double.tryParse(data['price']?.toString() ?? '0') ?? 0.0,
      costPrice: (data['cost_price'] is num)
          ? (data['cost_price'] as num).toDouble()
          : double.tryParse(data['cost_price']?.toString() ?? '0') ?? 0.0,
      category: parsedCat,
      catalogCategory: (rawCatalogCat != null && rawCatalogCat.trim().isNotEmpty)
          ? rawCatalogCat.trim()
          : inferCatalogCategory(parsedName, parsedCat),
      description: data['description']?.toString() ?? '',
      stock: (data['stock'] is num)
          ? (data['stock'] as num).toInt()
          : int.tryParse(data['stock']?.toString() ?? '0') ?? 0,
      soldCount: (data['sold_count'] is num)
          ? (data['sold_count'] as num).toInt()
          : int.tryParse(data['sold_count']?.toString() ?? '0') ?? 0,
      imageUrl: data['image_url']?.toString() ?? 'assets/promo/promoseserahan.png',
      isHidden: data['is_hidden'] == true,
      createdAt: data['created_at'] != null ? DateTime.tryParse(data['created_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toBaseJson({bool includeId = true}) {
    final map = <String, dynamic>{
      'code': code,
      'name': name,
      'price': price,
      'cost_price': costPrice,
      'category': category,
      'stock': stock,
      'sold_count': soldCount,
      'image_url': imageUrl,
      'is_hidden': isHidden,
    };
    if (includeId) map['id'] = id;
    return map;
  }

  Map<String, dynamic> toJson({bool includeId = true}) {
    final map = toBaseJson(includeId: includeId);
    map['catalog_category'] = catalogCategory;
    map['description'] = description;
    return map;
  }

  AdminProduct copyWith({
    String? id,
    String? code,
    String? name,
    double? price,
    double? costPrice,
    String? category,
    String? catalogCategory,
    String? description,
    int? stock,
    int? soldCount,
    String? imageUrl,
    bool? isHidden,
  }) {
    return AdminProduct(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      price: price ?? this.price,
      costPrice: costPrice ?? this.costPrice,
      category: category ?? this.category,
      catalogCategory: catalogCategory ?? this.catalogCategory,
      description: description ?? this.description,
      stock: stock ?? this.stock,
      soldCount: soldCount ?? this.soldCount,
      imageUrl: imageUrl ?? this.imageUrl,
      isHidden: isHidden ?? this.isHidden,
      createdAt: createdAt,
    );
  }
}

class StockLog {
  final String id;
  final String productId;
  final String productName;
  final String type; // 'MASUK' atau 'KELUAR'
  final int quantity;
  final int previousStock;
  final int newStock;
  final String note;
  final DateTime createdAt;

  StockLog({
    required this.id,
    required this.productId,
    required this.productName,
    required this.type,
    required this.quantity,
    required this.previousStock,
    required this.newStock,
    required this.note,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory StockLog.fromJson(Map<String, dynamic> data) {
    return StockLog(
      id: data['id']?.toString() ?? UniqueKey().toString(),
      productId: data['product_id']?.toString() ?? '',
      productName: data['product_name']?.toString() ?? '',
      type: data['type']?.toString() ?? 'MASUK',
      quantity: (data['quantity'] is num) ? (data['quantity'] as num).toInt() : 0,
      previousStock: (data['previous_stock'] is num) ? (data['previous_stock'] as num).toInt() : 0,
      newStock: (data['new_stock'] is num) ? (data['new_stock'] as num).toInt() : 0,
      note: data['note']?.toString() ?? '',
      createdAt: data['created_at'] != null ? DateTime.tryParse(data['created_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'product_id': productId,
      'product_name': productName,
      'type': type,
      'quantity': quantity,
      'previous_stock': previousStock,
      'new_stock': newStock,
      'note': note,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

class AppOrder {
  final String id;
  final String orderNumber;
  final String userId;
  final String customerName;
  final String customerPhone;
  final double totalPrice;
  final double shippingCost;
  final String deliveryType; // 'Delivery' atau 'Pickup'
  final String deliveryMethod;
  final String deliveryAddress;
  final String? pickupDate;
  final String? pickupTime;
  final String? pickupStore;
  final String? notes;
  final String paymentGateway;
  final String paymentMethod;
  final String paymentStatus;
  final String midtransOrderId;
  final String midtransTransactionId;
  final String status; // 'Diterima', 'Dikerjakan', 'Siap Diambil' / 'Dikirim', 'Selesai'
  final String? adminNote;
  final DateTime createdAt;
  final List<CartItem> items;

  AppOrder({
    required this.id,
    required this.orderNumber,
    required this.userId,
    required this.customerName,
    required this.customerPhone,
    required this.totalPrice,
    this.shippingCost = 0.0,
    required this.deliveryType,
    required this.deliveryMethod,
    required this.deliveryAddress,
    this.pickupDate,
    this.pickupTime,
    this.pickupStore,
    this.notes,
    this.paymentGateway = 'Midtrans',
    required this.paymentMethod,
    this.paymentStatus = 'settlement',
    required this.midtransOrderId,
    required this.midtransTransactionId,
    this.status = 'Diterima',
    this.adminNote,
    required this.createdAt,
    required this.items,
  });

  AppOrder copyWith({
    String? id,
    String? orderNumber,
    String? userId,
    String? customerName,
    String? customerPhone,
    double? totalPrice,
    double? shippingCost,
    String? deliveryType,
    String? deliveryMethod,
    String? deliveryAddress,
    String? pickupDate,
    String? pickupTime,
    String? pickupStore,
    String? notes,
    String? paymentGateway,
    String? paymentMethod,
    String? paymentStatus,
    String? midtransOrderId,
    String? midtransTransactionId,
    String? status,
    String? adminNote,
    DateTime? createdAt,
    List<CartItem>? items,
  }) {
    return AppOrder(
      id: id ?? this.id,
      orderNumber: orderNumber ?? this.orderNumber,
      userId: userId ?? this.userId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      totalPrice: totalPrice ?? this.totalPrice,
      shippingCost: shippingCost ?? this.shippingCost,
      deliveryType: deliveryType ?? this.deliveryType,
      deliveryMethod: deliveryMethod ?? this.deliveryMethod,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      pickupDate: pickupDate ?? this.pickupDate,
      pickupTime: pickupTime ?? this.pickupTime,
      pickupStore: pickupStore ?? this.pickupStore,
      notes: notes ?? this.notes,
      paymentGateway: paymentGateway ?? this.paymentGateway,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      midtransOrderId: midtransOrderId ?? this.midtransOrderId,
      midtransTransactionId: midtransTransactionId ?? this.midtransTransactionId,
      status: status ?? this.status,
      adminNote: adminNote ?? this.adminNote,
      createdAt: createdAt ?? this.createdAt,
      items: items ?? this.items,
    );
  }

  factory AppOrder.fromSupabase(Map<String, dynamic> map) {
    final rawItems = map['order_items'] as List? ?? [];
    final parsedItems = rawItems.map((item) {
      final pPrice = double.tryParse('${item['price']}') ?? 0.0;
      final priceStr = 'Rp ${pPrice.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
      return CartItem(
        name: _safeString(item['product_name']).isNotEmpty ? _safeString(item['product_name']) : 'Item Parselin',
        price: priceStr,
        imageAsset: 'assets/barang/alatsholat.png',
        quantity: item['quantity'] is int ? item['quantity'] : (int.tryParse('${item['quantity']}') ?? 1),
      );
    }).toList();

    final rawId = _safeString(map['id']);
    final rawNum = _safeString(map['order_number']);
    final orderNum = rawNum.isNotEmpty ? rawNum : 'PRSL-${rawId.substring(0, math.min(8, rawId.length))}';

    return AppOrder(
      id: rawId.isNotEmpty ? rawId : 'ord_${DateTime.now().millisecondsSinceEpoch}',
      orderNumber: orderNum,
      userId: _safeString(map['user_id']),
      customerName: _safeString(map['recipient_name']).isNotEmpty ? _safeString(map['recipient_name']) : 'Pelanggan',
      customerPhone: _safeString(map['recipient_phone']).isNotEmpty ? _safeString(map['recipient_phone']) : '-',
      totalPrice: double.tryParse('${map['total_price']}') ?? 0.0,
      shippingCost: double.tryParse('${map['shipping_cost']}') ?? 0.0,
      deliveryType: _safeString(map['delivery_type']).isNotEmpty ? _safeString(map['delivery_type']) : (_safeString(map['delivery_method']).toLowerCase().contains('pickup') ? 'Pickup' : 'Delivery'),
      deliveryMethod: _safeString(map['delivery_method']).isNotEmpty ? _safeString(map['delivery_method']) : 'Standar',
      deliveryAddress: _safeString(map['delivery_address']).isNotEmpty ? _safeString(map['delivery_address']) : '-',
      pickupDate: _safeString(map['pickup_date']).isNotEmpty ? _safeString(map['pickup_date']) : null,
      pickupTime: _safeString(map['pickup_time']).isNotEmpty ? _safeString(map['pickup_time']) : null,
      pickupStore: _safeString(map['pickup_store']).isNotEmpty ? _safeString(map['pickup_store']) : null,
      notes: _safeString(map['notes']).isNotEmpty ? _safeString(map['notes']) : null,
      paymentGateway: _safeString(map['payment_gateway']).isNotEmpty ? _safeString(map['payment_gateway']) : 'Midtrans',
      paymentMethod: _safeString(map['payment_method']).isNotEmpty ? _safeString(map['payment_method']) : 'Midtrans QRIS',
      paymentStatus: _safeString(map['payment_status']).isNotEmpty ? _safeString(map['payment_status']) : 'settlement',
      midtransOrderId: _safeString(map['midtrans_order_id']).isNotEmpty ? _safeString(map['midtrans_order_id']) : orderNum,
      midtransTransactionId: _safeString(map['midtrans_transaction_id']).isNotEmpty ? _safeString(map['midtrans_transaction_id']) : 'TRX-${DateTime.now().millisecondsSinceEpoch}',
      status: _safeString(map['status']).isNotEmpty ? _safeString(map['status']) : 'Diterima',
      adminNote: _safeString(map['admin_note']).isNotEmpty ? _safeString(map['admin_note']) : null,
      createdAt: map['created_at'] != null ? (DateTime.tryParse('${map['created_at']}') ?? DateTime.now()) : DateTime.now(),
      items: parsedItems,
    );
  }
}

class AdminRepository {
  static final ValueNotifier<int> productNotifier = ValueNotifier<int>(0);
  static String? lastProductSyncError;
  static int lastSyncedProductsCount = 0;

  static List<AdminProduct> _buildDefaultCatalog() {
    return [
      // ── 1. BARANG BUNDLING AWAL (TETAP DIPERTAHANKAN) ─────────────────────
      AdminProduct(
        id: 'bnd_1',
        code: 'BND-001',
        name: 'Seserahan Pernikahan Aesthetic',
        price: 150000,
        costPrice: 110000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Rangkaian seserahan pernikahan tema aesthetic modern',
        stock: 25,
        soldCount: 88,
        imageUrl: 'assets/promo/promoseserahan.png',
      ),
      AdminProduct(
        id: 'bnd_2',
        code: 'BND-002',
        name: 'Hampers Pernikahan Premium',
        price: 350000,
        costPrice: 260000,
        category: 'Barang bundling',
        catalogCategory: 'Hampers',
        description: 'Hampers pernikahan elegan untuk keluarga & kerabat',
        stock: 18,
        soldCount: 45,
        imageUrl: 'assets/ikon/ikonhampers.png',
      ),
      AdminProduct(
        id: 'bnd_3',
        code: 'BND-003',
        name: 'Seserahan Alat Sholat',
        price: 230000,
        costPrice: 172000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Set seserahan alat sholat elegan siap hantaran',
        stock: 39,
        soldCount: 70,
        imageUrl: 'assets/barang/alatsholat.png',
      ),
      AdminProduct(
        id: 'bnd_4',
        code: 'BND-004',
        name: 'Kotak Cincin Mewah & Mahar',
        price: 500000,
        costPrice: 380000,
        category: 'Barang bundling',
        catalogCategory: 'Mahar',
        description: 'Bundling kotak cincin mewah dan wadah mahar serasi',
        stock: 7,
        soldCount: 30,
        imageUrl: 'assets/ikon/ikonkotakcincin.png',
      ),
      AdminProduct(
        id: 'bnd_5',
        code: 'BND-005',
        name: 'Souvenir Pernikahan Eksklusif',
        price: 180000,
        costPrice: 130000,
        category: 'Barang bundling',
        catalogCategory: 'Souvenir',
        description: 'Souvenir eksklusif kemasan cantik untuk tamu VIP',
        stock: 50,
        soldCount: 110,
        imageUrl: 'assets/ikon/ikonsouvenir.png',
      ),

      // ── 2. KATALOG SESERAHAN LENGKAP ──────────────────────────────────────
      AdminProduct(
        id: 'ses_1',
        code: 'SES-001',
        name: 'Seserahan Sepatu dan Tas',
        price: 370000,
        costPrice: 260000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Hantaran eksklusif sepatu dan tas pesta',
        stock: 16,
        soldCount: 34,
        imageUrl: 'assets/ikon/ikonseserahan.png',
      ),
      AdminProduct(
        id: 'ses_2',
        code: 'SES-002',
        name: 'Paket Perlengkapan Sholat',
        price: 320000,
        costPrice: 225000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Mukena, sajadah, Al-Qur\'an, dan tasbih',
        stock: 24,
        soldCount: 52,
        imageUrl: 'assets/barang/seserahan_sholat.png',
      ),
      AdminProduct(
        id: 'ses_3',
        code: 'SES-003',
        name: 'Paket Skincare dan Makeup',
        price: 450000,
        costPrice: 315000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Rangkaian skincare wajah & perlengkapan makeup pilihan',
        stock: 20,
        soldCount: 64,
        imageUrl: 'assets/barang/seserahan_skincare.png',
      ),
      AdminProduct(
        id: 'ses_4',
        code: 'SES-004',
        name: 'Paket Tas, Sepatu & Sandal',
        price: 580000,
        costPrice: 410000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Paket lengkap tas, sepatu pesta, dan sandal cantik',
        stock: 14,
        soldCount: 38,
        imageUrl: 'assets/barang/seserahan_tas_sepatu.png',
      ),
      AdminProduct(
        id: 'ses_5',
        code: 'SES-005',
        name: 'Paket Pakaian dan Lingerie',
        price: 490000,
        costPrice: 345000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Set pakaian formal, busana harian, dan lingerie elegan',
        stock: 15,
        soldCount: 29,
        imageUrl: 'assets/barang/seserahan_pakaian.png',
      ),
      AdminProduct(
        id: 'ses_6',
        code: 'SES-006',
        name: 'Paket Perlengkapan Mandi & Tubuh',
        price: 285000,
        costPrice: 200000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Sabun, body lotion, lulur, dan perlengkapan mandi premium',
        stock: 28,
        soldCount: 47,
        imageUrl: 'assets/barang/seserahan_mandi.png',
      ),
      AdminProduct(
        id: 'ses_7',
        code: 'SES-007',
        name: 'Paket Kue, Buah & Makanan Tradisional',
        price: 340000,
        costPrice: 240000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Aneka kue hantaran, buah segar, dan makanan tradisional',
        stock: 18,
        soldCount: 41,
        imageUrl: 'assets/barang/seserahan_kue_buah.png',
      ),
      AdminProduct(
        id: 'ses_8',
        code: 'SES-008',
        name: 'Seserahan Paket Basic (5 Item)',
        price: 750000,
        costPrice: 540000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Pilihan ukuran paket Basic berisi 5 item seserahan',
        stock: 12,
        soldCount: 33,
        imageUrl: 'assets/barang/seserahan_paket_lengkap.png',
      ),
      AdminProduct(
        id: 'ses_9',
        code: 'SES-009',
        name: 'Seserahan Paket Premium (7 Item)',
        price: 1150000,
        costPrice: 820000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Pilihan ukuran paket Premium berisi 7 item seserahan',
        stock: 10,
        soldCount: 26,
        imageUrl: 'assets/barang/seserahan_paket_lengkap.png',
      ),
      AdminProduct(
        id: 'ses_10',
        code: 'SES-010',
        name: 'Seserahan Paket Exclusive (9 Item)',
        price: 1650000,
        costPrice: 1180000,
        category: 'Barang bundling',
        catalogCategory: 'Seserahan',
        description: 'Pilihan ukuran paket Exclusive berisi 9 item seserahan mewah',
        stock: 8,
        soldCount: 19,
        imageUrl: 'assets/barang/seserahan_paket_lengkap.png',
      ),

      // ── 3. KATALOG HAMPERS LENGKAP ────────────────────────────────────────
      AdminProduct(
        id: 'hmp_1',
        code: 'HMP-001',
        name: 'Hampers Bunga Segar',
        price: 230000,
        costPrice: 160000,
        category: 'Barang bundling',
        catalogCategory: 'Hampers',
        description: 'Rangkaian hampers dengan buket bunga segar pilihan',
        stock: 22,
        soldCount: 44,
        imageUrl: 'assets/barang/bungasegar.png',
      ),
      AdminProduct(
        id: 'hmp_2',
        code: 'HMP-002',
        name: 'Hampers Perawatan Diri',
        price: 140000,
        costPrice: 98000,
        category: 'Barang bundling',
        catalogCategory: 'Hampers',
        description: 'Set hampers bodycare harian yang lembut & harum',
        stock: 30,
        soldCount: 58,
        imageUrl: 'assets/barang/bodylotion.png',
      ),
      AdminProduct(
        id: 'hmp_3',
        code: 'HMP-003',
        name: 'Hampers Makanan',
        price: 245000,
        costPrice: 170000,
        category: 'Barang bundling',
        catalogCategory: 'Hampers',
        description: 'Kue kering, cokelat premium, teh, dan kopi pilihan',
        stock: 35,
        soldCount: 72,
        imageUrl: 'assets/barang/hampers_makanan.png',
      ),
      AdminProduct(
        id: 'hmp_4',
        code: 'HMP-004',
        name: 'Hampers Perawatan & Aromaterapi',
        price: 275000,
        costPrice: 192000,
        category: 'Barang bundling',
        catalogCategory: 'Hampers',
        description: 'Lilin aromaterapi, sabun artisan, dan parfum eksklusif',
        stock: 26,
        soldCount: 49,
        imageUrl: 'assets/barang/hampers_aromaterapi.png',
      ),
      AdminProduct(
        id: 'hmp_5',
        code: 'HMP-005',
        name: 'Hampers Orang Tua / Mertua',
        price: 420000,
        costPrice: 295000,
        category: 'Barang bundling',
        catalogCategory: 'Hampers',
        description: 'Bingkisan istimewa & elegan khusus orang tua / mertua',
        stock: 16,
        soldCount: 31,
        imageUrl: 'assets/barang/hampers_ortu.png',
      ),
      AdminProduct(
        id: 'hmp_6',
        code: 'HMP-006',
        name: 'Hampers Bridesmaid & Groomsmen',
        price: 195000,
        costPrice: 135000,
        category: 'Barang bundling',
        catalogCategory: 'Hampers',
        description: 'Hadiah spesial untuk bridesmaid dan groomsmen',
        stock: 40,
        soldCount: 85,
        imageUrl: 'assets/barang/hampers_bridesmaid.png',
      ),
      AdminProduct(
        id: 'hmp_7',
        code: 'HMP-007',
        name: 'Hampers Anniversary & Pasca Nikah',
        price: 360000,
        costPrice: 252000,
        category: 'Barang bundling',
        catalogCategory: 'Hampers',
        description: 'Kado romantis untuk anniversary atau hadiah pasca pernikahan',
        stock: 18,
        soldCount: 27,
        imageUrl: 'assets/barang/hampers_anniversary.png',
      ),

      // ── 4. KATALOG MAHAR LENGKAP ──────────────────────────────────────────
      AdminProduct(
        id: 'mhr_1',
        code: 'MHR-001',
        name: 'Mahar Akrilik Premium',
        price: 450000,
        costPrice: 315000,
        category: 'Barang bundling',
        catalogCategory: 'Mahar',
        description: 'Wadah mahar akrilik transparan dengan dekorasi bunga',
        stock: 15,
        soldCount: 42,
        imageUrl: 'assets/ikon/ikonmahar.png',
      ),
      AdminProduct(
        id: 'mhr_2',
        code: 'MHR-002',
        name: 'Mahar Seperangkat Alat Sholat',
        price: 320000,
        costPrice: 224000,
        category: 'Barang bundling',
        catalogCategory: 'Mahar',
        description: 'Mahar seperangkat alat sholat berhias elegan',
        stock: 20,
        soldCount: 55,
        imageUrl: 'assets/barang/alatsholat.png',
      ),
      AdminProduct(
        id: 'mhr_3',
        code: 'MHR-003',
        name: 'Mahar Uang Dekorasi',
        price: 380000,
        costPrice: 265000,
        category: 'Barang bundling',
        catalogCategory: 'Mahar',
        description: 'Frame uang, dekorasi uang tunai bentuk bunga / kipas',
        stock: 18,
        soldCount: 61,
        imageUrl: 'assets/barang/mahar_uang.png',
      ),
      AdminProduct(
        id: 'mhr_4',
        code: 'MHR-004',
        name: 'Mahar Logam Mulia / Emas',
        price: 490000,
        costPrice: 345000,
        category: 'Barang bundling',
        catalogCategory: 'Mahar',
        description: 'Kotak mahar eksklusif untuk logam mulia & perhiasan',
        stock: 12,
        soldCount: 36,
        imageUrl: 'assets/barang/mahar_emas.png',
      ),
      AdminProduct(
        id: 'mhr_5',
        code: 'MHR-005',
        name: 'Mahar Alat Sholat Eksklusif',
        price: 350000,
        costPrice: 245000,
        category: 'Barang bundling',
        catalogCategory: 'Mahar',
        description: 'Dekorasi mahar alat sholat lengkap dalam baki hias',
        stock: 16,
        soldCount: 39,
        imageUrl: 'assets/barang/seserahan_sholat.png',
      ),
      AdminProduct(
        id: 'mhr_6',
        code: 'MHR-006',
        name: 'Mahar Al-Qur\'an dengan Hiasan',
        price: 310000,
        costPrice: 215000,
        category: 'Barang bundling',
        catalogCategory: 'Mahar',
        description: 'Al-Qur\'an cantik dengan hiasan bunga & kotak pelindung',
        stock: 22,
        soldCount: 48,
        imageUrl: 'assets/barang/mahar_alquran.png',
      ),
      AdminProduct(
        id: 'mhr_7',
        code: 'MHR-007',
        name: 'Custom Mahar Sesuai Request',
        price: 420000,
        costPrice: 290000,
        category: 'Barang bundling',
        catalogCategory: 'Mahar',
        description: 'Custom tulisan nama pasangan, tanggal akad & warna tema',
        stock: 14,
        soldCount: 53,
        imageUrl: 'assets/barang/mahar_custom.png',
      ),

      // ── 5. KATALOG KOTAK CINCIN LENGKAP ───────────────────────────────────
      AdminProduct(
        id: 'kcn_1',
        code: 'KCN-001',
        name: 'Kotak Cincin Kayu Rustic',
        price: 125000,
        costPrice: 85000,
        category: 'Barang satuan',
        catalogCategory: 'Kotak Cincin',
        description: 'Kotak cincin kayu alami gaya rustic estetik',
        stock: 32,
        soldCount: 68,
        imageUrl: 'assets/ikon/ikonkotakcincin.png',
      ),
      AdminProduct(
        id: 'kcn_2',
        code: 'KCN-002',
        name: 'Set Cincin & Kotak Beludru',
        price: 3000000,
        costPrice: 2250000,
        category: 'Barang bundling',
        catalogCategory: 'Kotak Cincin',
        description: 'Paket cincin pernikahan lengkap dengan kotak beludru',
        stock: 8,
        soldCount: 18,
        imageUrl: 'assets/barang/cincin.png',
      ),
      AdminProduct(
        id: 'kcn_3',
        code: 'KCN-003',
        name: 'Kotak Cincin Akad Nikah',
        price: 145000,
        costPrice: 98000,
        category: 'Barang satuan',
        catalogCategory: 'Kotak Cincin',
        description: 'Wadah cincin akad nikah untuk satu atau sepasang cincin',
        stock: 36,
        soldCount: 74,
        imageUrl: 'assets/barang/kotak_cincin_akad.png',
      ),
      AdminProduct(
        id: 'kcn_4',
        code: 'KCN-004',
        name: 'Kotak Cincin Tunangan / Lamaran',
        price: 135000,
        costPrice: 92000,
        category: 'Barang satuan',
        catalogCategory: 'Kotak Cincin',
        description: 'Desain manis khusus momen tunangan dan lamaran',
        stock: 30,
        soldCount: 62,
        imageUrl: 'assets/barang/kotak_cincin_lamaran.png',
      ),
      AdminProduct(
        id: 'kcn_5',
        code: 'KCN-005',
        name: 'Kotak Cincin Beludru, Kayu & Akrilik',
        price: 165000,
        costPrice: 112000,
        category: 'Barang satuan',
        catalogCategory: 'Kotak Cincin',
        description: 'Pilihan bahan premium beludru, kayu, atau akrilik bening',
        stock: 25,
        soldCount: 51,
        imageUrl: 'assets/barang/kotak_cincin_akad.png',
      ),
      AdminProduct(
        id: 'kcn_6',
        code: 'KCN-006',
        name: 'Kotak Cincin Engraving Nama & Inisial',
        price: 190000,
        costPrice: 128000,
        category: 'Barang satuan',
        catalogCategory: 'Kotak Cincin',
        description: 'Kotak cincin custom ukiran nama & inisial (engraving)',
        stock: 20,
        soldCount: 59,
        imageUrl: 'assets/barang/kotak_cincin_engraving.png',
      ),
      AdminProduct(
        id: 'kcn_7',
        code: 'KCN-007',
        name: 'Bantal Cincin (Ring Pillow)',
        price: 115000,
        costPrice: 78000,
        category: 'Barang satuan',
        catalogCategory: 'Kotak Cincin',
        description: 'Bantal cincin pita satin elegan untuk pembawa cincin',
        stock: 28,
        soldCount: 43,
        imageUrl: 'assets/barang/bantal_cincin.png',
      ),

      // ── 6. KATALOG SOUVENIR LENGKAP ───────────────────────────────────────
      AdminProduct(
        id: 'svn_1',
        code: 'SVN-001',
        name: 'Souvenir Mini Skincare Set',
        price: 110000,
        costPrice: 76000,
        category: 'Barang satuan',
        catalogCategory: 'Souvenir',
        description: 'Paket souvenir mini skincare praktis & bermanfaat',
        stock: 45,
        soldCount: 80,
        imageUrl: 'assets/barang/facialwash.png',
      ),
      AdminProduct(
        id: 'svn_2',
        code: 'SVN-002',
        name: 'Souvenir Praktis (Tote Bag / Mug / Ganci)',
        price: 18000,
        costPrice: 12000,
        category: 'Barang satuan',
        catalogCategory: 'Souvenir',
        description: 'Pilihan tote bag, mug estetik, atau gantungan kunci',
        stock: 250,
        soldCount: 420,
        imageUrl: 'assets/barang/souvenir_praktis.png',
      ),
      AdminProduct(
        id: 'svn_3',
        code: 'SVN-003',
        name: 'Souvenir Makanan (Kue / Madu / Cokelat)',
        price: 22000,
        costPrice: 15000,
        category: 'Barang satuan',
        catalogCategory: 'Souvenir',
        description: 'Toples kue mini, madu murni, atau cokelat kemasan manis',
        stock: 200,
        soldCount: 350,
        imageUrl: 'assets/barang/souvenir_makanan.png',
      ),
      AdminProduct(
        id: 'svn_4',
        code: 'SVN-004',
        name: 'Souvenir Tanaman (Kaktus Mini / Sukulen)',
        price: 25000,
        costPrice: 17000,
        category: 'Barang satuan',
        catalogCategory: 'Souvenir',
        description: 'Tanaman kaktus mini atau sukulen segar dengan pot mini',
        stock: 150,
        soldCount: 290,
        imageUrl: 'assets/barang/souvenir_tanaman.png',
      ),
      AdminProduct(
        id: 'svn_5',
        code: 'SVN-005',
        name: 'Souvenir Custom Nama & Tanggal',
        price: 20000,
        costPrice: 13500,
        category: 'Barang satuan',
        catalogCategory: 'Souvenir',
        description: 'Stiker, pouch, atau sabun custom nama pengantin & tanggal',
        stock: 300,
        soldCount: 510,
        imageUrl: 'assets/barang/souvenir_custom.png',
      ),
      AdminProduct(
        id: 'svn_6',
        code: 'SVN-006',
        name: 'Paket Bundling Souvenir (50 pcs)',
        price: 750000,
        costPrice: 525000,
        category: 'Barang bundling',
        catalogCategory: 'Souvenir',
        description: 'Paket bundling hemat souvenir pernikahan isi 50 pcs',
        stock: 20,
        soldCount: 46,
        imageUrl: 'assets/barang/souvenir_bundling.png',
      ),
      AdminProduct(
        id: 'svn_7',
        code: 'SVN-007',
        name: 'Paket Bundling Souvenir (100 pcs)',
        price: 1400000,
        costPrice: 980000,
        category: 'Barang bundling',
        catalogCategory: 'Souvenir',
        description: 'Paket bundling hemat souvenir pernikahan isi 100 pcs',
        stock: 15,
        soldCount: 38,
        imageUrl: 'assets/barang/souvenir_bundling.png',
      ),
      AdminProduct(
        id: 'svn_8',
        code: 'SVN-008',
        name: 'Paket Bundling Souvenir (200 pcs)',
        price: 2600000,
        costPrice: 1820000,
        category: 'Barang bundling',
        catalogCategory: 'Souvenir',
        description: 'Paket bundling hemat souvenir pernikahan isi 200 pcs',
        stock: 10,
        soldCount: 24,
        imageUrl: 'assets/barang/souvenir_bundling.png',
      ),

      // ── 7. BARANG SATUAN AWAL (TETAP DIPERTAHANKAN) ───────────────────────
      AdminProduct(
        id: 'stn_1',
        code: 'STN-001',
        name: 'Facial wash',
        price: 110000,
        costPrice: 80000,
        category: 'Barang satuan',
        catalogCategory: 'Barang',
        description: 'Pembersih wajah lembut untuk isi seserahan / hampers',
        stock: 45,
        soldCount: 95,
        imageUrl: 'assets/barang/facialwash.png',
      ),
      AdminProduct(
        id: 'stn_2',
        code: 'STN-002',
        name: 'Body lotion',
        price: 140000,
        costPrice: 100000,
        category: 'Barang satuan',
        catalogCategory: 'Barang',
        description: 'Body lotion wangi lembut untuk perawatan tubuh',
        stock: 30,
        soldCount: 60,
        imageUrl: 'assets/barang/bodylotion.png',
      ),
      AdminProduct(
        id: 'stn_3',
        code: 'STN-003',
        name: 'Alat sholat',
        price: 230000,
        costPrice: 172000,
        category: 'Barang satuan',
        catalogCategory: 'Barang',
        description: 'Perlengkapan sholat satuan kualitas premium',
        stock: 39,
        soldCount: 70,
        imageUrl: 'assets/barang/alatsholat.png',
      ),
      AdminProduct(
        id: 'stn_4',
        code: 'STN-004',
        name: 'Cincin',
        price: 3000000,
        costPrice: 2400000,
        category: 'Barang satuan',
        catalogCategory: 'Barang',
        description: 'Sepasang cincin pernikahan elegan berkualitas tinggi',
        stock: 12,
        soldCount: 25,
        imageUrl: 'assets/barang/cincin.png',
      ),
      AdminProduct(
        id: 'stn_5',
        code: 'STN-005',
        name: 'Bunga segar',
        price: 230000,
        costPrice: 160000,
        category: 'Barang satuan',
        catalogCategory: 'Barang',
        description: 'Buket bunga segar untuk pelengkap hantaran',
        stock: 20,
        soldCount: 54,
        imageUrl: 'assets/barang/bungasegar.png',
      ),
      AdminProduct(
        id: 'stn_6',
        code: 'STN-006',
        name: 'Kotak Cincin Mewah',
        price: 85000,
        costPrice: 50000,
        category: 'Barang satuan',
        catalogCategory: 'Kotak Cincin',
        description: 'Kotak cincin beludru elegan untuk acara spesial',
        stock: 4,
        soldCount: 120,
        imageUrl: 'assets/ikon/ikonkotakcincin.png',
      ),
    ];
  }

  static final List<AdminProduct> _products = _buildDefaultCatalog();

  static final List<StockLog> _stockLogs = [
    StockLog(
      id: 'log1',
      productId: 'bnd_3',
      productName: 'Seserahan Alat Sholat',
      type: 'MASUK',
      quantity: 50,
      previousStock: 0,
      newStock: 50,
      note: 'Stok awal gudang',
      createdAt: DateTime.now().subtract(const Duration(days: 15)),
    ),
    StockLog(
      id: 'log2',
      productId: 'bnd_3',
      productName: 'Seserahan Alat Sholat',
      type: 'KELUAR',
      quantity: 11,
      previousStock: 50,
      newStock: 39,
      note: 'Penjualan Checkout #ORD-8921',
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
    StockLog(
      id: 'log3',
      productId: 'stn_6',
      productName: 'Kotak Cincin Mewah',
      type: 'MASUK',
      quantity: 20,
      previousStock: 4,
      newStock: 24,
      note: 'Restok supplier lokal',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];

  static final ValueNotifier<int> orderNotifier = ValueNotifier<int>(0);
  static final List<AppOrder> _orders = [
    AppOrder(
      id: 'ord_demo_1',
      orderNumber: 'PRSL-20261108-0821',
      userId: 'demo_user_1',
      customerName: 'hasan',
      customerPhone: '087881205314',
      totalPrice: 230000,
      shippingCost: 0,
      deliveryType: 'Pickup',
      deliveryMethod: 'Pickup (Ambil Sendiri di Toko)',
      deliveryAddress: 'Galeri Kemang No. 45, Jakarta Selatan',
      pickupDate: 'Hari Ini',
      pickupTime: '13:00 - 15:00 WIB',
      pickupStore: 'Galeri Kemang No. 45, Jakarta Selatan',
      notes: 'Mohon dirangkai dengan pita warna peach lembut',
      paymentGateway: 'Midtrans',
      paymentMethod: 'Midtrans - QRIS (GoPay/ShopeePay)',
      paymentStatus: 'settlement',
      midtransOrderId: 'PRSL-20261108-0821',
      midtransTransactionId: 'TRX-MID-99210291',
      status: 'Dikerjakan',
      adminNote: 'Sedang proses perangkaian kotak mahar dan pita peach',
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      items: [
        const CartItem(
          name: 'Seserahan Alat Sholat',
          price: 'Rp 230.000',
          imageAsset: 'assets/barang/alatsholat.png',
          quantity: 1,
        ),
      ],
    ),
  ];

  static bool _isInitialized = false;

  static List<AdminProduct> get products => List.unmodifiable(_products);
  static List<StockLog> get stockLogs => List.unmodifiable(_stockLogs);
  static List<AppOrder> get orders => List.unmodifiable(_orders);

  static void addOrder(AppOrder order) {
    _orders.removeWhere((o) => o.id == order.id || o.orderNumber == order.orderNumber);
    _orders.insert(0, order);
    orderNotifier.value++;
  }

  static Future<void> updateOrderStatus(String orderId, String newStatus, {String? adminNote}) async {
    final idx = _orders.indexWhere((o) => o.id == orderId || o.orderNumber == orderId);
    if (idx != -1) {
      final old = _orders[idx];
      _orders[idx] = old.copyWith(
        status: newStatus,
        adminNote: adminNote ?? old.adminNote,
      );
      orderNotifier.value++;

      try {
        await supabase.from('orders').update({
          'status': newStatus,
          'admin_note': adminNote ?? old.adminNote,
          'updated_at': DateTime.now().toIso8601String(),
        }).or('id.eq.$orderId,order_number.eq.$orderId');
      } catch (e) {
        debugPrint('Supabase status update error: $e');
        try {
          await supabase.from('orders').update({
            'status': newStatus,
          }).or('id.eq.$orderId,order_number.eq.$orderId');
        } catch (_) {}
      }
    }
  }

  static Future<void> syncOrdersFromSupabase() async {
    try {
      final res = await supabase
          .from('orders')
          .select('*, order_items(*)')
          .order('created_at', ascending: false);
      if (res is List && res.isNotEmpty) {
        for (final row in res) {
          final mapped = AppOrder.fromSupabase(row);
          final existingIdx = _orders.indexWhere((o) => o.id == mapped.id || o.orderNumber == mapped.orderNumber);
          if (existingIdx == -1) {
            _orders.add(mapped);
          } else {
            _orders[existingIdx] = mapped;
          }
        }
        orderNotifier.value++;
      }
    } catch (e) {
      debugPrint('Supabase orders sync info: $e');
    }
  }

  static Future<void> init() async {
    if (_isInitialized) return;
    _isInitialized = true;
    await syncFromSupabase();
    await syncOrdersFromSupabase();
  }

  /// Helper internal untuk upsert satu/banyak produk ke Supabase dengan fallback otomatis
  /// jika kolom tambahan (catalog_category/description) belum ada di tabel products.
  static Future<String?> _upsertProductsToSupabase(List<AdminProduct> items) async {
    if (items.isEmpty) return null;
    try {
      await supabase
          .from('products')
          .upsert(items.map((p) => p.toJson()).toList(), onConflict: 'id');
      return null;
    } catch (e1) {
      final err1 = e1.toString();
      // Fallback 1: tabel belum punya kolom catalog_category / description
      if (err1.contains('catalog_category') ||
          err1.contains('description') ||
          err1.contains('PGRST204') ||
          err1.contains('42703')) {
        try {
          await supabase
              .from('products')
              .upsert(items.map((p) => p.toBaseJson()).toList(), onConflict: 'id');
          return null;
        } catch (e2) {
          return _insertProductsWithoutIdFallback(items, e2.toString());
        }
      }
      // Fallback 2: kolom id bertipe UUID / int8 / bigint / integer
      if (err1.contains('22P02') ||
          err1.contains('uuid') ||
          err1.contains('integer') ||
          err1.contains('bigint') ||
          err1.contains('int8')) {
        return _insertProductsWithoutIdFallback(items, err1);
      }
      return err1;
    }
  }

  static Future<String?> _insertProductsWithoutIdFallback(
    List<AdminProduct> items,
    String previousError,
  ) async {
    try {
      await supabase
          .from('products')
          .insert(items.map((p) => p.toJson(includeId: false)).toList());
      return null;
    } catch (_) {
      try {
        await supabase
            .from('products')
            .insert(items.map((p) => p.toBaseJson(includeId: false)).toList());
        return null;
      } catch (e3) {
        return '$previousError | $e3';
      }
    }
  }

  /// Sinkronisasi penuh antara katalog aplikasi (50 produk lengkap) & tabel Supabase `products`.
  /// Produk baru yang belum ada di Supabase otomatis di-insert/upsert ke database.
  static Future<Map<String, dynamic>> syncAllCatalogToSupabase() async {
    lastProductSyncError = null;
    try {
      dynamic res;
      try {
        res = await supabase.from('products').select().order('created_at', ascending: false);
      } catch (_) {
        res = await supabase.from('products').select();
      }
      final dbProducts = (res is List)
          ? res.map((item) => AdminProduct.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminProduct>[];

      final defaultCatalog = _buildDefaultCatalog();
      final dbById = {for (final p in dbProducts) p.id: p};
      final dbByName = {for (final p in dbProducts) p.name.toLowerCase().trim(): p};
      final defaultById = {for (final p in defaultCatalog) p.id: p};
      final defaultByName = {for (final p in defaultCatalog) p.name.toLowerCase().trim(): p};

      // Enrich DB rows with catalogCategory/description from default catalog if missing
      final merged = <AdminProduct>[];
      final seenNames = <String>{};

      for (final dbItem in dbProducts) {
        final keyName = dbItem.name.toLowerCase().trim();
        final def = defaultById[dbItem.id] ?? defaultByName[keyName];
        final enriched = def != null
            ? dbItem.copyWith(
                catalogCategory: dbItem.catalogCategory.isNotEmpty
                    ? dbItem.catalogCategory
                    : def.catalogCategory,
                description: dbItem.description.isNotEmpty ? dbItem.description : def.description,
              )
            : dbItem;
        merged.add(enriched);
        seenNames.add(keyName);
      }

      // Cari produk katalog lokal yang belum ada di database Supabase
      final missingInDb = <AdminProduct>[];
      for (final def in defaultCatalog) {
        final keyName = def.name.toLowerCase().trim();
        if (!dbById.containsKey(def.id) && !dbByName.containsKey(keyName)) {
          missingInDb.add(def);
          if (!seenNames.contains(keyName)) {
            merged.add(def);
            seenNames.add(keyName);
          }
        }
      }

      String? pushError;
      if (missingInDb.isNotEmpty) {
        pushError = await _upsertProductsToSupabase(missingInDb);
      }

      _products
        ..clear()
        ..addAll(merged);
      lastSyncedProductsCount = missingInDb.length;
      lastProductSyncError = pushError;
      productNotifier.value++;

      return {
        'ok': pushError == null,
        'synced': missingInDb.length,
        'total': _products.length,
        'error': pushError,
      };
    } catch (e) {
      final errStr = e.toString();
      lastProductSyncError = errStr;
      debugPrint('Supabase products sync info: $errStr');
      productNotifier.value++;
      return {
        'ok': false,
        'synced': 0,
        'total': _products.length,
        'error': errStr,
      };
    }
  }

  static Future<void> syncFromSupabase() async {
    await syncAllCatalogToSupabase();

    try {
      final logsRes = await supabase.from('stock_logs').select().order('created_at', ascending: false);
      if (logsRes is List && logsRes.isNotEmpty) {
        final dbLogs = logsRes.map((item) => StockLog.fromJson(item)).toList();
        _stockLogs.clear();
        _stockLogs.addAll(dbLogs);
      }
    } catch (e) {
      debugPrint('Supabase stock_logs sync info: $e');
    }
  }

  static Future<String?> addProduct(AdminProduct prod) async {
    _products.insert(0, prod);
    productNotifier.value++;

    // Buat log masuk untuk stok awal
    final log = StockLog(
      id: 'log_${DateTime.now().millisecondsSinceEpoch}',
      productId: prod.id,
      productName: prod.name,
      type: 'MASUK',
      quantity: prod.stock,
      previousStock: 0,
      newStock: prod.stock,
      note: 'Stok awal penambahan produk baru',
    );
    _stockLogs.insert(0, log);

    // Sync to Supabase (with automatic schema/id fallback)
    final dbErr = await _upsertProductsToSupabase([prod]);
    if (dbErr != null) {
      debugPrint('Error inserting product to Supabase: $dbErr');
    }
    try {
      await supabase.from('stock_logs').insert(log.toJson());
    } catch (e) {
      debugPrint('Info stock_logs insert: $e');
    }
    return dbErr;
  }

  static Future<String?> updateProduct(AdminProduct updated, {int? stockChange, String? stockNote}) async {
    final idx = _products.indexWhere((p) => p.id == updated.id);
    String? dbErr;
    if (idx != -1) {
      final oldProduct = _products[idx];
      _products[idx] = updated;
      productNotifier.value++;

      if (stockChange != null && stockChange != 0) {
        final isMasuk = stockChange > 0;
        final log = StockLog(
          id: 'log_${DateTime.now().millisecondsSinceEpoch}',
          productId: updated.id,
          productName: updated.name,
          type: isMasuk ? 'MASUK' : 'KELUAR',
          quantity: stockChange.abs(),
          previousStock: oldProduct.stock,
          newStock: updated.stock,
          note: stockNote ?? (isMasuk ? 'Penambahan stok manual' : 'Pengurangan stok manual'),
        );
        _stockLogs.insert(0, log);

        try {
          await supabase.from('stock_logs').insert(log.toJson());
        } catch (_) {}
      }

      try {
        await supabase.from('products').update(updated.toJson(includeId: false)).eq('id', updated.id);
      } catch (e) {
        try {
          await supabase.from('products').update(updated.toBaseJson(includeId: false)).eq('id', updated.id);
        } catch (e2) {
          dbErr = e2.toString();
          debugPrint('Error updating Supabase product: $e2');
        }
      }
    }
    return dbErr;
  }

  static Future<void> toggleHide(String id) async {
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx != -1) {
      final p = _products[idx];
      final newHidden = !p.isHidden;
      _products[idx] = p.copyWith(isHidden: newHidden);
      productNotifier.value++;

      try {
        await supabase.from('products').update({'is_hidden': newHidden}).eq('id', id);
      } catch (_) {}
    }
  }

  static Future<void> deleteProduct(String id) async {
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx != -1) {
      final p = _products[idx];
      _products.removeAt(idx);
      productNotifier.value++;

      final log = StockLog(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}',
        productId: id,
        productName: p.name,
        type: 'KELUAR',
        quantity: p.stock,
        previousStock: p.stock,
        newStock: 0,
        note: 'Penghapusan produk dari gudang',
      );
      _stockLogs.insert(0, log);

      try {
        await supabase.from('products').delete().eq('id', id);
        await supabase.from('stock_logs').insert(log.toJson());
      } catch (_) {}
    }
  }

  static Future<void> recordCheckout(
    List<CartItem> items, {
    String? orderNumber,
    String? customerName,
  }) async {
    for (final item in items) {
      final idx = _products.indexWhere(
        (p) => p.name.toLowerCase().trim() == item.name.toLowerCase().trim(),
      );
      if (idx != -1) {
        final p = _products[idx];
        final qty = item.quantity > 0 ? item.quantity : 1;
        final newStock = (p.stock - qty) < 0 ? 0 : (p.stock - qty);
        final newSold = p.soldCount + qty;

        _products[idx] = p.copyWith(stock: newStock, soldCount: newSold);

        final orderDesc = orderNumber != null ? ' - Order #$orderNumber' : '';
        final custDesc = customerName != null ? ' ($customerName)' : '';

        final log = StockLog(
          id: 'log_${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(9999)}',
          productId: p.id,
          productName: p.name,
          type: 'KELUAR',
          quantity: qty,
          previousStock: p.stock,
          newStock: newStock,
          note: 'Penjualan Midtrans ($qty item)$orderDesc$custDesc',
        );
        _stockLogs.insert(0, log);

        try {
          await supabase.from('products').update({
            'stock': newStock,
            'sold_count': newSold,
          }).eq('id', p.id);
          await supabase.from('stock_logs').insert(log.toJson());
        } catch (e) {
          debugPrint('Error updating stock in Supabase: $e');
        }
      }
    }
    productNotifier.value++;
  }
}


// ============================================================================
// TAB: ADMIN ORDERS (KELOLA PESANAN MASUK & STATUS LIVE)
// ============================================================================

class AdminOrdersTab extends StatefulWidget {
  final VoidCallback onBackToDashboard;
  const AdminOrdersTab({super.key, required this.onBackToDashboard});

  @override
  State<AdminOrdersTab> createState() => _AdminOrdersTabState();
}

class _AdminOrdersTabState extends State<AdminOrdersTab> {
  String _selectedFilter = 'Semua';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    AdminRepository.syncOrdersFromSupabase().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showUpdateStatusDialog(AppOrder order) {
    String currentStatus = order.status;
    final noteController = TextEditingController(text: order.adminNote ?? '');

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isPickup = order.deliveryType.toLowerCase().contains('pickup');
          final statusOptions = [
            'Diterima',
            'Dikerjakan',
            isPickup ? 'Siap Diambil' : 'Dikirim',
            'Selesai',
          ];

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                const Icon(Icons.edit_note, color: primaryPurple),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Update Status Order ${order.orderNumber}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pilih Status Live Pengerjaan:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: statusOptions.map((st) {
                      final isSelected = currentStatus == st;
                      return ChoiceChip(
                        label: Text(
                          st,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected ? Colors.white : Colors.black87,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: primaryPurple,
                        backgroundColor: Colors.grey.shade100,
                        onSelected: (val) {
                          if (val) setDialogState(() => currentStatus = st);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Catatan Live untuk Pelanggan (Muncul di Tracking User):',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: noteController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: 'Contoh: Sedang merangkai pita warna peach, atau Nomor Resi JNE-9921',
                      hintStyle: const TextStyle(fontSize: 11, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Batal', style: TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryPurple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
                  Navigator.pop(dialogCtx);
                  await AdminRepository.updateOrderStatus(
                    order.id,
                    currentStatus,
                    adminNote: noteController.text.trim().isEmpty ? null : noteController.text.trim(),
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Status order ${order.orderNumber} berhasil diupdate ke "$currentStatus"'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                },
                child: const Text('Simpan Status & Catatan', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _quickAdvanceStatus(AppOrder order) async {
    final isPickup = order.deliveryType.toLowerCase().contains('pickup');
    String newStatus;
    if (order.status == 'Diterima') {
      newStatus = 'Dikerjakan';
    } else if (order.status == 'Dikerjakan') {
      newStatus = isPickup ? 'Siap Diambil' : 'Dikirim';
    } else {
      return; // Tahap Selesai dilakukan oleh pembeli saat paket diterima
    }

    await AdminRepository.updateOrderStatus(order.id, newStatus);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pesanan ${order.orderNumber} dialihkan ke "$newStatus"'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AdminRepository.orderNotifier,
      builder: (context, _, __) {
        final allOrders = AdminRepository.orders;

        final query = _searchController.text.trim().toLowerCase();
        final filtered = allOrders.where((o) {
          if (_selectedFilter == 'Diterima' && o.status != 'Diterima') return false;
          if (_selectedFilter == 'Dikerjakan' && o.status != 'Dikerjakan') return false;
          if (_selectedFilter == 'Siap / Kirim' && !(o.status == 'Siap Diambil' || o.status == 'Dikirim')) return false;
          if (_selectedFilter == 'Selesai' && o.status != 'Selesai') return false;

          if (query.isNotEmpty) {
            return o.orderNumber.toLowerCase().contains(query) ||
                o.customerName.toLowerCase().contains(query) ||
                o.customerPhone.toLowerCase().contains(query);
          }
          return true;
        }).toList();

        final countDiterima = allOrders.where((o) => o.status == 'Diterima').length;
        final countDikerjakan = allOrders.where((o) => o.status == 'Dikerjakan').length;
        final countSiap = allOrders.where((o) => o.status == 'Siap Diambil' || o.status == 'Dikirim').length;
        final countSelesai = allOrders.where((o) => o.status == 'Selesai').length;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kelola Orders Masuk',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2E1C2B)),
                      ),
                      Text(
                        'Total ${allOrders.length} pesanan tercatat',
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.refresh, color: primaryPurple),
                        tooltip: 'Sinkronisasi Supabase',
                        onPressed: () async {
                          await AdminRepository.syncOrdersFromSupabase();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Pesanan berhasil disinkronkan!'), duration: Duration(seconds: 1)),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Search Box
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari no. order, nama pemesan, no. hp...',
                    hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
                    prefixIcon: const Icon(Icons.search, size: 20, color: Colors.grey),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 12),

              // Filter Chips Bar
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip('Semua', allOrders.length),
                    const SizedBox(width: 8),
                    _filterChip('Diterima', countDiterima),
                    const SizedBox(width: 8),
                    _filterChip('Dikerjakan', countDikerjakan),
                    const SizedBox(width: 8),
                    _filterChip('Siap / Kirim', countSiap),
                    const SizedBox(width: 8),
                    _filterChip('Selesai', countSelesai),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Orders List
              if (filtered.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFF0DCEE)),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.inbox_outlined, size: 48, color: Color(0xFFCBA8C9)),
                      SizedBox(height: 12),
                      Text(
                        'Tidak Ada Pesanan',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Belum ada pesanan dengan kriteria filter ini.',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              else
                ...filtered.map((order) => _buildAdminOrderCard(order)),
            ],
          ),
        );
      },
    );
  }

  Widget _filterChip(String label, int count) {
    final isSelected = _selectedFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? primaryPurple : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? primaryPurple : const Color(0xFFE2E8F0)),
          boxShadow: [
            if (isSelected)
              BoxShadow(
                color: primaryPurple.withOpacity(0.2),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? Colors.white : Colors.black87,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white.withOpacity(0.25) : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminOrderCard(AppOrder order) {
    final isPickup = order.deliveryType.toLowerCase().contains('pickup');
    final dateStr = '${order.createdAt.day.toString().padLeft(2, '0')}/${order.createdAt.month.toString().padLeft(2, '0')}/${order.createdAt.year} ${order.createdAt.hour.toString().padLeft(2, '0')}:${order.createdAt.minute.toString().padLeft(2, '0')}';

    Color statusColor;
    IconData statusIcon;
    switch (order.status) {
      case 'Selesai':
        statusColor = Colors.blue.shade700;
        statusColor = Colors.blue.shade700;
        statusIcon = isPickup ? Icons.storefront : Icons.local_shipping;
        break;
      case 'Dikerjakan':
        statusColor = Colors.purple.shade700;
        statusIcon = Icons.auto_awesome;
        break;
      default:
        statusColor = const Color(0xFFD97706);
        statusIcon = Icons.receipt_long;
    }

    final totalFormatted = 'Rp ${order.totalPrice.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF0DCEE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Order number, date, and status chip
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          order.orderNumber,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: order.orderNumber));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Nomor order disalin!'), duration: Duration(seconds: 1)),
                            );
                          },
                          child: const Icon(Icons.copy, size: 14, color: Colors.grey),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dateStr,
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: statusColor.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, color: statusColor, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      order.status,
                      style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 18),

          // Row 2: Customer information & Delivery info
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.person, size: 15, color: primaryPurple),
                    const SizedBox(width: 6),
                    Text(
                      '${order.customerName} (${order.customerPhone})',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      isPickup ? Icons.storefront : Icons.local_shipping_outlined,
                      size: 15,
                      color: isPickup ? const Color(0xFFC2410C) : const Color(0xFF1D4ED8),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        isPickup
                            ? '🏬 Pick Up: ${order.pickupDate ?? "Hari Ini"} (${order.pickupTime ?? "Slot Galeri"})'
                            : '🚚 Delivery: ${order.deliveryAddress}',
                        style: const TextStyle(fontSize: 11, color: Colors.black87),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (order.notes != null && order.notes!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.note_outlined, size: 14, color: Colors.grey),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Catatan: ${order.notes}',
                          style: const TextStyle(fontSize: 10, color: Colors.grey, fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Row 3: Items Ordered
          ...order.items.map((it) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '• ${it.name} (${it.quantity}x)',
                        style: const TextStyle(fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      it.price ?? 'Rp 0',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              )),
          const Divider(height: 16),

          // Row 4: Total Price & Midtrans settlement
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Pembayaran Lunas',
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.green),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    order.paymentMethod,
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
              ),
              Text(
                totalFormatted,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: primaryPurple),
              ),
            ],
          ),

          // Row 5: Admin Live Note (if any)
          if (order.adminNote != null && order.adminNote!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.campaign, size: 14, color: Color(0xFFD97706)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Catatan Live: ${order.adminNote}',
                      style: const TextStyle(fontSize: 10, color: Color(0xFF78350F)),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Row 6: Interactive Live Order Actions
          Row(
            children: [
              // Quick Progression Button (Diterima -> Dikerjakan -> Siap/Kirim)
              if (order.status == 'Diterima' || order.status == 'Dikerjakan') ...[
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryPurple,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => _quickAdvanceStatus(order),
                    icon: Icon(
                      order.status == 'Diterima'
                          ? Icons.auto_awesome
                          : (isPickup ? Icons.storefront : Icons.local_shipping),
                      size: 15,
                    ),
                    label: Text(
                      order.status == 'Diterima'
                          ? 'Mulai Kerjakan'
                          : (isPickup ? 'Tandai Siap Diambil' : 'Kirim Paket'),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ] else if (order.status == 'Siap Diambil' || order.status == 'Dikirim') ...[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.hourglass_top_rounded, color: Color(0xFFD97706), size: 14),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isPickup ? 'Menunggu diambil pemesan' : 'Menunggu diterima pemesan',
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryPurple,
                  side: const BorderSide(color: Color(0xFFD8B4CE)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => _showUpdateStatusDialog(order),
                icon: const Icon(Icons.edit_note, size: 16),
                label: const Text(
                  'Ubah Status & Catatan',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// ADMIN MAIN SCREEN & NAVIGATION
// ============================================================================

class AdminMainScreen extends StatefulWidget {
  final int initialTab;
  final AdminProduct? editProduct;
  const AdminMainScreen({super.key, this.initialTab = 0, this.editProduct});

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  late int _currentTab;
  AdminProduct? _productToEdit;

  @override
  void initState() {
    super.initState();
    _currentTab = widget.initialTab;
    _productToEdit = widget.editProduct;
    AdminRepository.init().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _onEditProduct(AdminProduct prod) {
    setState(() {
      _productToEdit = prod;
      _currentTab = 3; // Pindah ke tab STOK MENU / CRUD
    });
  }

  void _onProductSaved() {
    setState(() {
      _productToEdit = null;
      _currentTab = 2; // Kembali ke Gudang
    });
  }

  @override
  Widget build(BuildContext context) {
    const coralOrange = Color(0xFFFF6E40);
    const unselectedColor = Color(0xFFA0A0A0);

    return Scaffold(
      backgroundColor: const Color(0xFFFCF5FA),
      body: SafeArea(
        child: IndexedStack(
          index: _currentTab,
          children: [
            AdminDashboardTab(
              onNavigateToGudang: () => setState(() => _currentTab = 2),
              onNavigateToOrders: () => setState(() => _currentTab = 1),
              onNavigateToKeuangan: () => setState(() => _currentTab = 4),
            ),
            AdminOrdersTab(
              onBackToDashboard: () => setState(() => _currentTab = 0),
            ),
            AdminGudangTab(
              onEditProduct: _onEditProduct,
              onAddNew: () => setState(() {
                _productToEdit = null;
                _currentTab = 3;
              }),
            ),
            AdminCrudTab(
              productToEdit: _productToEdit,
              onSaved: _onProductSaved,
              onCancel: () => setState(() {
                _productToEdit = null;
                _currentTab = 2;
              }),
            ),
            const AdminMutasiTab(),
            const AdminProfileTab(),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFFF2F4),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentTab,
          onTap: (index) {
            setState(() {
              if (index != 3 && _productToEdit != null) {
                _productToEdit = null;
              }
              _currentTab = index;
            });
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: const Color(0xFFFFF2F4),
          selectedItemColor: coralOrange,
          unselectedItemColor: unselectedColor,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          elevation: 0,
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            BottomNavigationBarItem(
              icon: ValueListenableBuilder<int>(
                valueListenable: AdminRepository.orderNotifier,
                builder: (context, _, __) {
                  final pendingCount = AdminRepository.orders.where((o) => o.status != 'Selesai').length;
                  if (pendingCount > 0) {
                    return Badge(
                      label: Text('$pendingCount', style: const TextStyle(fontSize: 10)),
                      backgroundColor: Colors.red,
                      child: const Icon(Icons.shopping_bag_outlined),
                    );
                  }
                  return const Icon(Icons.shopping_bag_outlined);
                },
              ),
              activeIcon: const Icon(Icons.shopping_bag),
              label: 'Orders',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.inventory_2_outlined),
              activeIcon: Icon(Icons.inventory_2),
              label: 'Gudang',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.add_box_outlined),
              activeIcon: Icon(Icons.add_box),
              label: 'Katalog',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.monetization_on_outlined),
              activeIcon: Icon(Icons.monetization_on),
              label: 'Keuangan',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TAB 1: GUDANG (STOK GUDANG) - PERSIS FOTO 1
// ============================================================================

class AdminGudangTab extends StatefulWidget {
  final Function(AdminProduct) onEditProduct;
  final VoidCallback onAddNew;

  const AdminGudangTab({
    super.key,
    required this.onEditProduct,
    required this.onAddNew,
  });

  @override
  State<AdminGudangTab> createState() => _AdminGudangTabState();
}

class _AdminGudangTabState extends State<AdminGudangTab> {
  String _selectedCategory = 'Barang bundling'; // 'Barang satuan' vs 'Barang bundling'
  String _selectedFilter = 'Semua'; // 'Semua', 'Stok menipis', 'Tidak laku < 30 hari'
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAdjustStockDialog(AdminProduct prod) {
    final qtyCtrl = TextEditingController(text: '1');
    final noteCtrl = TextEditingController(text: 'Penyesuaian stok gudang');
    bool isMasuk = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Kelola Stok: ${prod.name}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Stok saat ini: ${prod.stock}', style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Barang Masuk (+)')),
                      selected: isMasuk,
                      selectedColor: Colors.green.shade100,
                      onSelected: (val) => setDlgState(() {
                        isMasuk = true;
                        noteCtrl.text = 'Restok barang masuk';
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Barang Keluar (-)')),
                      selected: !isMasuk,
                      selectedColor: Colors.red.shade100,
                      onSelected: (val) => setDlgState(() {
                        isMasuk = false;
                        noteCtrl.text = 'Barang keluar / rusak / retur';
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Jumlah',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: InputDecoration(
                  labelText: 'Keterangan',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isMasuk ? Colors.green : Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                if (qty <= 0) return;

                final change = isMasuk ? qty : -qty;
                final newStock = (prod.stock + change) < 0 ? 0 : (prod.stock + change);
                final updated = prod.copyWith(stock: newStock);

                await AdminRepository.updateProduct(
                  updated,
                  stockChange: change,
                  stockNote: noteCtrl.text.trim(),
                );

                if (context.mounted) {
                  Navigator.pop(ctx);
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Stok ${prod.name} berhasil diperbarui: $newStock'),
                      backgroundColor: isMasuk ? Colors.green : Colors.orange,
                    ),
                  );
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryPurple = Color(0xFF884271);
    const borderColor = Color(0xFFD4B0CC);

    final all = AdminRepository.products;

    // Filter berdasarkan kategori tab
    var filtered = all.where((p) {
      final matchesCategory = p.category.toLowerCase().trim() == _selectedCategory.toLowerCase().trim();
      return matchesCategory;
    }).toList();

    // Filter berdasarkan chip
    if (_selectedFilter == 'Stok menipis') {
      filtered = filtered.where((p) => p.stock <= 10).toList();
    } else if (_selectedFilter == 'Tidak laku < 30 hari') {
      filtered = filtered.where((p) => p.soldCount <= 10).toList();
    } else if (['Seserahan', 'Hampers', 'Mahar', 'Kotak Cincin', 'Souvenir'].contains(_selectedFilter)) {
      filtered = all.where((p) => p.catalogCategory == _selectedFilter).toList();
    }

    // Filter berdasarkan pencarian
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((p) {
        return p.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            p.code.toLowerCase().contains(_searchQuery.toLowerCase());
      }).toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      children: [
                        Text('🌤️', style: TextStyle(fontSize: 22)),
                      ],
                    ),
                  ),
                  const Text(
                    'Hai, Admin',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF4A3445),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Stok Gudang (${all.length} Produk)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2E1C2B),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () async {
                      final res = await AdminRepository.syncAllCatalogToSupabase();
                      if (!mounted) return;
                      setState(() {});
                      final ok = res['ok'] == true;
                      final synced = res['synced'] ?? 0;
                      final total = res['total'] ?? 0;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? (synced > 0
                                    ? 'Berhasil sinkron $synced produk baru ke Supabase ($total total produk)'
                                    : 'Database Supabase sudah sinkron ($total produk)')
                                : 'Gagal sinkron ke Supabase: ${res['error']}',
                          ),
                          backgroundColor: ok ? Colors.green : Colors.orange.shade800,
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6ECF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cloud_sync_rounded, size: 15, color: primaryPurple),
                          SizedBox(width: 5),
                          Text(
                            'Sync DB',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: primaryPurple,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Segment Switcher: Barang satuan vs Barang bundling
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedCategory = 'Barang satuan'),
                        child: Container(
                          decoration: BoxDecoration(
                            color: _selectedCategory == 'Barang satuan' ? primaryPurple : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _selectedCategory == 'Barang satuan' ? primaryPurple : borderColor,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Barang satuan',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: _selectedCategory == 'Barang satuan' ? Colors.white : primaryPurple,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedCategory = 'Barang bundling'),
                        child: Container(
                          decoration: BoxDecoration(
                            color: _selectedCategory == 'Barang bundling' ? primaryPurple : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _selectedCategory == 'Barang bundling' ? primaryPurple : borderColor,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Barang bundling',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: _selectedCategory == 'Barang bundling' ? Colors.white : primaryPurple,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Search field: "Nama barang"
              Container(
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: const InputDecoration(
                    hintText: 'Nama barang',
                    hintStyle: TextStyle(fontSize: 12, color: Color(0xFF9E9E9E)),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Filter Chips: Semua, Stok menipis, Tidak laku < 30 hari
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('Semua'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Seserahan'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Hampers'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Mahar'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Kotak Cincin'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Souvenir'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Stok menipis'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Tidak laku < 30 hari'),
                  ],
                ),
              ),
            ],
          ),
        ),

        // List Cards
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.inventory_2_outlined, size: 50, color: Colors.grey),
                      const SizedBox(height: 10),
                      Text(
                        'Tidak ada barang di kategori $_selectedCategory',
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: primaryPurple, foregroundColor: Colors.white),
                        onPressed: widget.onAddNew,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Tambah Barang Baru'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return _buildProductCard(item);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label) {
    const primaryPurple = Color(0xFF884271);
    const borderColor = Color(0xFFD4B0CC);
    final isSelected = _selectedFilter == label;

    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? primaryPurple : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? primaryPurple : borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? Colors.white : primaryPurple,
          ),
        ),
      ),
    );
  }

  Widget _buildProductCard(AdminProduct prod) {
    const primaryPurple = Color(0xFF884271);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: prod.isHidden ? Colors.grey.shade100 : Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Gambar barang
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 78,
              height: 78,
              child: _buildUniversalImage(prod.imageUrl, width: 78, height: 78, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 12),

          // Detail Barang
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Nama + Terjual
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        prod.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: prod.isHidden ? Colors.grey : const Color(0xFF2E1C2B),
                          decoration: prod.isHidden ? TextDecoration.lineThrough : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '${prod.soldCount} Terjual',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF27AE60),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Harga Jual + Modal
                Row(
                  children: [
                    Text(
                      'Rp ${_formatNumber(prod.price.toInt())}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2E1C2B),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Rp ${_formatNumber(prod.costPrice.toInt())} (modal)',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8E8E93),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Stok
                Row(
                  children: [
                    Text(
                      'Stok : ${prod.stock}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: prod.stock <= 5 ? Colors.red : const Color(0xFF4A4A4A),
                      ),
                    ),
                    if (prod.stock <= 5) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Menipis',
                          style: TextStyle(fontSize: 9, color: Colors.red, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),

                // Tombol Aksi: Edit, Sembunyikan/Tampilkan, Stok
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => widget.onEditProduct(prod),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: primaryPurple,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Edit',
                          style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () async {
                        final updated = prod.copyWith(isHidden: !prod.isHidden);
                        await AdminRepository.updateProduct(updated);
                        if (mounted) setState(() {});
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFD4B0CC)),
                        ),
                        child: Text(
                          prod.isHidden ? 'Tampilkan' : 'Sembunyikan',
                          style: const TextStyle(fontSize: 10, color: primaryPurple, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => _showAdjustStockDialog(prod),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.swap_vert, size: 13, color: primaryPurple),
                            SizedBox(width: 2),
                            Text(
                              'Stok',
                              style: TextStyle(fontSize: 10, color: primaryPurple, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatNumber(int number) {
    return number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
  }
}

// ============================================================================
// TAB 2: STOK MENU / CRUD (TAMBAH & EDIT)
// ============================================================================

class AdminCrudTab extends StatefulWidget {
  final AdminProduct? productToEdit;
  final VoidCallback onSaved;
  final VoidCallback onCancel;

  const AdminCrudTab({
    super.key,
    this.productToEdit,
    required this.onSaved,
    required this.onCancel,
  });

  @override
  State<AdminCrudTab> createState() => _AdminCrudTabState();
}

class _AdminCrudTabState extends State<AdminCrudTab> {
  late TextEditingController _nameController;
  late TextEditingController _priceController;
  late TextEditingController _costController;
  late TextEditingController _codeController;
  late TextEditingController _descController;
  late String _selectedCategory;
  late String _selectedCatalogCategory;
  String _imageUrl = '';
  String? _selectedFileName;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final p = widget.productToEdit;
    _nameController = TextEditingController(text: p?.name ?? '');
    _priceController = TextEditingController(text: p != null ? p.price.toInt().toString() : '');
    _costController = TextEditingController(text: p != null ? p.costPrice.toInt().toString() : '');
    _codeController = TextEditingController(text: p?.code ?? 'BRG-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}');
    _descController = TextEditingController(text: p?.description ?? '');
    _selectedCategory = p?.category ?? 'Barang bundling';
    _selectedCatalogCategory = p?.catalogCategory ?? 'Seserahan';
    if (!['Seserahan', 'Hampers', 'Mahar', 'Kotak Cincin', 'Souvenir', 'Barang'].contains(_selectedCatalogCategory)) {
      _selectedCatalogCategory = 'Seserahan';
    }
    if (p != null && p.imageUrl.isNotEmpty) {
      _imageUrl = p.imageUrl;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _costController.dispose();
    _codeController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _pickFileFromDevice() {
    try {
      final uploadInput = html.FileUploadInputElement()..accept = 'image/*';
      uploadInput.click();

      uploadInput.onChange.listen((e) {
        final files = uploadInput.files;
        if (files != null && files.isNotEmpty) {
          final file = files[0];
          final reader = html.FileReader();

          reader.onLoadEnd.listen((e) {
            final res = reader.result;
            if (res != null && mounted) {
              setState(() {
                _imageUrl = _safeString(res);
                _selectedFileName = file.name;
              });
            }
          });

          reader.readAsDataUrl(file);
        }
      });
    } catch (e) {
      debugPrint('Error picking file: $e');
    }
  }

  Widget _buildPreviewImage(String url) {
    return _buildUniversalImage(url, fit: BoxFit.cover);
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final price = double.tryParse(_priceController.text.trim()) ?? 0.0;
    final cost = double.tryParse(_costController.text.trim()) ?? (price * 0.7);
    final code = _codeController.text.trim();
    final stock = widget.productToEdit?.stock ?? 10;

    if (name.isEmpty || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lengkapi nama barang dan harga terlebih dahulu')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (widget.productToEdit != null) {
        final old = widget.productToEdit!;
        final stockDiff = stock - old.stock;
        final updated = old.copyWith(
          name: name,
          price: price,
          costPrice: cost,
          code: code,
          category: _selectedCategory,
          catalogCategory: _selectedCatalogCategory,
          description: _descController.text.trim(),
          stock: stock,
          imageUrl: _imageUrl,
        );
        final dbErr = await AdminRepository.updateProduct(
          updated,
          stockChange: stockDiff != 0 ? stockDiff : null,
          stockNote: stockDiff != 0 ? 'Update stok saat edit barang' : null,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                dbErr == null
                    ? 'Barang "$name" berhasil diperbarui di Database'
                    : 'Diperbarui lokal (DB info: $dbErr)',
              ),
              backgroundColor: dbErr == null ? Colors.green : Colors.orange.shade800,
            ),
          );
        }
      } else {
        final newProd = AdminProduct(
          id: 'prod_${DateTime.now().millisecondsSinceEpoch}',
          code: code.isNotEmpty
              ? code
              : 'BRG-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}',
          name: name,
          price: price,
          costPrice: cost,
          category: _selectedCategory,
          catalogCategory: _selectedCatalogCategory,
          description: _descController.text.trim(),
          stock: 10,
          imageUrl: _imageUrl.isNotEmpty
              ? _imageUrl
              : 'assets/promo/promoseserahan.png',
        );
        final dbErr = await AdminRepository.addProduct(newProd);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                dbErr == null
                    ? 'Barang "$name" berhasil disimpan ke Database Supabase'
                    : 'Tersimpan lokal (DB belum sinkron: $dbErr)',
              ),
              backgroundColor: dbErr == null ? Colors.green : Colors.orange.shade800,
            ),
          );
        }
      }

      if (mounted) {
        widget.onSaved();
      }
    } catch (e) {
      debugPrint('Error saving product: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan barang: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.productToEdit != null;
    const borderColor = Color(0xFFE0CFE0);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isEdit ? 'EDIT BARANG' : 'STOK MENU',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2E1C2B),
                  letterSpacing: 0.4,
                ),
              ),
              if (isEdit)
                TextButton.icon(
                  onPressed: widget.onCancel,
                  icon: const Icon(Icons.close, size: 16, color: Colors.redAccent),
                  label: const Text(
                    'Batal Edit',
                    style: TextStyle(fontSize: 12, color: Colors.redAccent),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),

          GestureDetector(
            onTap: _pickFileFromDevice,
            child: Container(
              height: 170,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: borderColor, width: 1.4),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: _imageUrl.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _buildPreviewImage(_imageUrl),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.photo_camera, size: 14, color: Colors.white),
                                  const SizedBox(width: 4),
                                  Text(
                                    _selectedFileName ?? 'Ganti Foto',
                                    style: const TextStyle(color: Colors.white, fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add, size: 36, color: Color(0xFF8C7B8B)),
                        SizedBox(height: 6),
                        Text(
                          'Pilih Foto Produk',
                          style: TextStyle(fontSize: 12, color: Color(0xFF8C7B8B)),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),

          _buildFieldLabel('Nama barang'),
          _buildPillTextField(
            controller: _nameController,
            hint: 'Contoh: Seserahan Alat Sholat',
            borderColor: borderColor,
          ),
          const SizedBox(height: 12),

          _buildFieldLabel('Harga barang'),
          _buildPillTextField(
            controller: _priceController,
            hint: 'Contoh: 230000',
            prefix: 'Rp ',
            keyboardType: TextInputType.number,
            borderColor: borderColor,
          ),
          const SizedBox(height: 12),

          _buildFieldLabel('Harga modal (opsional)'),
          _buildPillTextField(
            controller: _costController,
            hint: 'Contoh: 170000',
            prefix: 'Rp ',
            keyboardType: TextInputType.number,
            borderColor: borderColor,
          ),
          const SizedBox(height: 12),

          _buildFieldLabel('Kode barang'),
          _buildPillTextField(
            controller: _codeController,
            hint: 'Contoh: BRG-001',
            borderColor: borderColor,
          ),
          const SizedBox(height: 12),

          _buildFieldLabel('Kategori barang'),
          Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: borderColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedCategory,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down, color: primaryPurple),
                style: const TextStyle(fontSize: 13, color: Color(0xFF2E1C2B)),
                items: const [
                  DropdownMenuItem(value: 'Barang bundling', child: Center(child: Text('Barang bundling'))),
                  DropdownMenuItem(value: 'Barang satuan', child: Center(child: Text('Barang satuan'))),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _selectedCategory = val);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),

          _buildFieldLabel('Kategori katalog pembeli'),
          Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: borderColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedCatalogCategory,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down, color: primaryPurple),
                style: const TextStyle(fontSize: 13, color: Color(0xFF2E1C2B)),
                items: const [
                  DropdownMenuItem(value: 'Seserahan', child: Center(child: Text('Seserahan'))),
                  DropdownMenuItem(value: 'Hampers', child: Center(child: Text('Hampers'))),
                  DropdownMenuItem(value: 'Mahar', child: Center(child: Text('Mahar'))),
                  DropdownMenuItem(value: 'Kotak Cincin', child: Center(child: Text('Kotak Cincin'))),
                  DropdownMenuItem(value: 'Souvenir', child: Center(child: Text('Souvenir'))),
                  DropdownMenuItem(value: 'Barang', child: Center(child: Text('Barang Satuan'))),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _selectedCatalogCategory = val);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),

          _buildFieldLabel('Deskripsi singkat (opsional)'),
          _buildPillTextField(
            controller: _descController,
            hint: 'Contoh: Mukena, sajadah, Al-Quran & tasbih',
            borderColor: borderColor,
          ),
          const SizedBox(height: 22),

          Center(
            child: SizedBox(
              width: 210,
              height: 44,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryPurple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  elevation: 1,
                ),
                onPressed: _isLoading ? null : _submit,
                child: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        isEdit ? 'Simpan Perubahan' : 'Tambahkan',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF4A3748),
        ),
      ),
    );
  }

  Widget _buildPillTextField({
    required TextEditingController controller,
    required String hint,
    required Color borderColor,
    String? prefix,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, color: Color(0xFF2E1C2B)),
        decoration: InputDecoration(
          hintText: hint,
          prefixText: prefix,
          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFFBDBDBD)),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
        ),
      ),
    );
  }
}

// ============================================================================
// HELPER KALKULASI KEUANGAN ADMIN (PEMASUKAN, MODAL HPP, KEUNTUNGAN, MARGIN)
// ============================================================================

class _OrderFinanceDetail {
  final AppOrder order;
  final double grossRevenue;
  final double productRevenue;
  final double shippingCost;
  final double costOfGoods;
  final double netProfit;

  const _OrderFinanceDetail({
    required this.order,
    required this.grossRevenue,
    required this.productRevenue,
    required this.shippingCost,
    required this.costOfGoods,
    required this.netProfit,
  });
}

class _AdminFinanceSnapshot {
  final double totalGrossRevenue;
  final double totalProductRevenue;
  final double totalShippingRevenue;
  final double totalCostOfGoods;
  final double totalNetProfit;
  final double profitMarginPercent;
  final double completedRevenue;
  final double inProgressRevenue;
  final double todayRevenue;
  final double monthRevenue;
  final double averageOrderValue;
  final double warehouseCostAsset;
  final double warehouseSellValue;
  final double warehousePotentialProfit;
  final int totalOrders;
  final int completedOrders;
  final int pickupCount;
  final double pickupRevenue;
  final int deliveryCount;
  final double deliveryRevenue;
  final Map<String, double> revenueByPaymentMethod;
  final Map<String, int> countByPaymentMethod;
  final List<_OrderFinanceDetail> orderDetails;

  const _AdminFinanceSnapshot({
    required this.totalGrossRevenue,
    required this.totalProductRevenue,
    required this.totalShippingRevenue,
    required this.totalCostOfGoods,
    required this.totalNetProfit,
    required this.profitMarginPercent,
    required this.completedRevenue,
    required this.inProgressRevenue,
    required this.todayRevenue,
    required this.monthRevenue,
    required this.averageOrderValue,
    required this.warehouseCostAsset,
    required this.warehouseSellValue,
    required this.warehousePotentialProfit,
    required this.totalOrders,
    required this.completedOrders,
    required this.pickupCount,
    required this.pickupRevenue,
    required this.deliveryCount,
    required this.deliveryRevenue,
    required this.revenueByPaymentMethod,
    required this.countByPaymentMethod,
    required this.orderDetails,
  });

  static double _parseRupiahString(String? text) {
    if (text == null || text.isEmpty) return 0.0;
    final clean = text
        .replaceAll('Rp', '')
        .replaceAll('.', '')
        .replaceAll(',', '')
        .replaceAll(' ', '');
    return double.tryParse(clean) ?? 0.0;
  }

  static _AdminFinanceSnapshot compute() {
    final orders = AdminRepository.orders;
    final prods = AdminRepository.products;
    final now = DateTime.now();

    double grossRev = 0;
    double prodRev = 0;
    double shipRev = 0;
    double totalHpp = 0;
    double completedRev = 0;
    double progressRev = 0;
    double todayRev = 0;
    double monthRev = 0;
    int completedCount = 0;
    int pickupCnt = 0;
    double pickupRev = 0;
    int deliveryCnt = 0;
    double deliveryRev = 0;
    final Map<String, double> byMethodRev = {};
    final Map<String, int> byMethodCnt = {};
    final List<_OrderFinanceDetail> details = [];

    for (final ord in orders) {
      final orderGross = ord.totalPrice;
      final orderShip = ord.shippingCost;
      final orderProdRev = math.max(0.0, orderGross - orderShip);

      double orderHpp = 0.0;
      if (ord.items.isNotEmpty) {
        for (final item in ord.items) {
          final matched = prods.where(
            (p) => p.name.toLowerCase().trim() == item.name.toLowerCase().trim(),
          );
          if (matched.isNotEmpty && matched.first.costPrice > 0) {
            orderHpp += matched.first.costPrice * item.quantity;
          } else {
            final unitP = _parseRupiahString(item.price);
            orderHpp += (unitP * 0.70) * item.quantity;
          }
        }
      } else {
        orderHpp = orderProdRev * 0.70;
      }

      if (orderHpp > orderProdRev && orderProdRev > 0) {
        orderHpp = orderProdRev * 0.72;
      }
      final orderProfit = math.max(0.0, orderProdRev - orderHpp);

      grossRev += orderGross;
      prodRev += orderProdRev;
      shipRev += orderShip;
      totalHpp += orderHpp;

      if (ord.status == 'Selesai') {
        completedRev += orderGross;
        completedCount++;
      } else {
        progressRev += orderGross;
      }

      if (ord.createdAt.year == now.year &&
          ord.createdAt.month == now.month &&
          ord.createdAt.day == now.day) {
        todayRev += orderGross;
      }
      if (ord.createdAt.year == now.year && ord.createdAt.month == now.month) {
        monthRev += orderGross;
      }

      final isPickup = ord.deliveryType.toLowerCase().contains('pickup');
      if (isPickup) {
        pickupCnt++;
        pickupRev += orderGross;
      } else {
        deliveryCnt++;
        deliveryRev += orderGross;
      }

      final methodKey = ord.paymentMethod.trim().isEmpty
          ? 'Pembayaran Otomatis'
          : ord.paymentMethod.trim();
      byMethodRev[methodKey] = (byMethodRev[methodKey] ?? 0.0) + orderGross;
      byMethodCnt[methodKey] = (byMethodCnt[methodKey] ?? 0) + 1;

      details.add(
        _OrderFinanceDetail(
          order: ord,
          grossRevenue: orderGross,
          productRevenue: orderProdRev,
          shippingCost: orderShip,
          costOfGoods: orderHpp,
          netProfit: orderProfit,
        ),
      );
    }

    final totalProfit = math.max(0.0, prodRev - totalHpp);
    final marginPct = prodRev > 0 ? (totalProfit / prodRev) * 100.0 : 0.0;
    final aov = orders.isNotEmpty ? grossRev / orders.length : 0.0;

    final whCost = prods.fold<double>(0.0, (s, p) => s + (p.costPrice * p.stock));
    final whSell = prods.fold<double>(0.0, (s, p) => s + (p.price * p.stock));
    final whPotProfit = math.max(0.0, whSell - whCost);

    return _AdminFinanceSnapshot(
      totalGrossRevenue: grossRev,
      totalProductRevenue: prodRev,
      totalShippingRevenue: shipRev,
      totalCostOfGoods: totalHpp,
      totalNetProfit: totalProfit,
      profitMarginPercent: marginPct,
      completedRevenue: completedRev,
      inProgressRevenue: progressRev,
      todayRevenue: todayRev,
      monthRevenue: monthRev,
      averageOrderValue: aov,
      warehouseCostAsset: whCost,
      warehouseSellValue: whSell,
      warehousePotentialProfit: whPotProfit,
      totalOrders: orders.length,
      completedOrders: completedCount,
      pickupCount: pickupCnt,
      pickupRevenue: pickupRev,
      deliveryCount: deliveryCnt,
      deliveryRevenue: deliveryRev,
      revenueByPaymentMethod: byMethodRev,
      countByPaymentMethod: byMethodCnt,
      orderDetails: details,
    );
  }

  static String formatRp(double amount) {
    final val = amount.round();
    final formatted = val.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp $formatted';
  }
}

// ============================================================================
// TAB 4: KEUANGAN DETAIL (PEMASUKAN, KEUNTUNGAN, ARUS KAS & MUTASI STOK)
// ============================================================================

class AdminMutasiTab extends StatefulWidget {
  const AdminMutasiTab({super.key});

  @override
  State<AdminMutasiTab> createState() => _AdminMutasiTabState();
}

class _AdminMutasiTabState extends State<AdminMutasiTab> {
  int _activeSection = 0; // 0: Ringkasan Keuangan, 1: Riwayat Pemasukan, 2: Mutasi Stok
  String _orderStatusFilter = 'Semua'; // 'Semua', 'Selesai', 'Proses'
  String _stockFilter = 'Semua'; // 'Semua', 'MASUK', 'KELUAR'

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AdminRepository.orderNotifier,
      builder: (context, _, _) {
        final fin = _AdminFinanceSnapshot.compute();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Laporan Keuangan & Laba',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2E1C2B),
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Pemasukan, modal HPP, laba bersih & arus kas',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10.5, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.trending_up_rounded, size: 14, color: Colors.green.shade700),
                            const SizedBox(width: 4),
                            Text(
                              'Margin ${fin.profitMarginPercent.toStringAsFixed(1)}%',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.green.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5EEF4),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        _buildSectionTab(0, 'Ringkasan', Icons.pie_chart_outline_rounded),
                        _buildSectionTab(1, 'Pemasukan', Icons.payments_outlined),
                        _buildSectionTab(2, 'Mutasi Stok', Icons.swap_vert_rounded),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: _activeSection == 0
                  ? _buildFinanceOverview(fin)
                  : _activeSection == 1
                      ? _buildIncomeTransactions(fin)
                      : _buildStockMutations(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSectionTab(int idx, String label, IconData icon) {
    final active = _activeSection == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeSection = idx),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? primaryPurple : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 13.5, color: active ? Colors.white : primaryPurple),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: active ? Colors.white : primaryPurple,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFinanceOverview(_AdminFinanceSnapshot fin) {
    final profitRatio = fin.totalProductRevenue > 0
        ? (fin.totalNetProfit / fin.totalProductRevenue).clamp(0.0, 1.0)
        : 0.0;
    final costRatio = 1.0 - profitRatio;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6B2D5C), Color(0xFF9C4B86)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: primaryPurple.withValues(alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Pemasukan Kotor (Omzet)',
                      style: TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${fin.totalOrders} Transaksi',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _AdminFinanceSnapshot.formatRp(fin.totalGrossRevenue),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.savings_rounded, color: Color(0xFF86EFAC), size: 13),
                                SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Keuntungan Bersih',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: Color(0xFFDCFCE7), fontSize: 10),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _AdminFinanceSnapshot.formatRp(fin.totalNetProfit),
                                style: const TextStyle(
                                  color: Color(0xFF86EFAC),
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 34,
                        color: Colors.white24,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.shopping_cart_checkout, color: Color(0xFFFDE68A), size: 13),
                                SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Total Modal (HPP)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: Color(0xFFFEF3C7), fontSize: 10),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _AdminFinanceSnapshot.formatRp(fin.totalCostOfGoods),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _buildMetricCard(
                'Pemasukan Hari Ini',
                _AdminFinanceSnapshot.formatRp(fin.todayRevenue),
                'Update real-time',
                Icons.today_rounded,
                Colors.teal,
              ),
              _buildMetricCard(
                'Pemasukan Bulan Ini',
                _AdminFinanceSnapshot.formatRp(fin.monthRevenue),
                'Akumulasi bulan berjalan',
                Icons.calendar_month_rounded,
                Colors.indigo,
              ),
              _buildMetricCard(
                'Dana Selesai (Cair)',
                _AdminFinanceSnapshot.formatRp(fin.completedRevenue),
                '${fin.completedOrders} pesanan selesai',
                Icons.verified_rounded,
                Colors.green,
              ),
              _buildMetricCard(
                'Dana Dalam Proses',
                _AdminFinanceSnapshot.formatRp(fin.inProgressRevenue),
                '${fin.totalOrders - fin.completedOrders} pesanan aktif',
                Icons.hourglass_top_rounded,
                Colors.orange,
              ),
            ],
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Analisis Laba Rugi & Efisiensi',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF2E1C2B)),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: math.max(1, (costRatio * 100).round()),
                        child: Container(height: 12, color: const Color(0xFFF59E0B)),
                      ),
                      Expanded(
                        flex: math.max(1, (profitRatio * 100).round()),
                        child: Container(height: 12, color: const Color(0xFF16A34A)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(width: 10, height: 10, decoration: const BoxDecoration(color: Color(0xFFF59E0B), shape: BoxShape.circle)),
                        const SizedBox(width: 5),
                        Text(
                          'Modal HPP (${(costRatio * 100).toStringAsFixed(1)}%)',
                          style: const TextStyle(fontSize: 11, color: Colors.black87),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Container(width: 10, height: 10, decoration: const BoxDecoration(color: Color(0xFF16A34A), shape: BoxShape.circle)),
                        const SizedBox(width: 5),
                        Text(
                          'Keuntungan (${(profitRatio * 100).toStringAsFixed(1)}%)',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 22),
                _buildBreakdownRow('Penjualan Produk (Excl. Ongkir)', _AdminFinanceSnapshot.formatRp(fin.totalProductRevenue), Colors.black87),
                const SizedBox(height: 7),
                _buildBreakdownRow('Total Ongkos Kirim Diterima', _AdminFinanceSnapshot.formatRp(fin.totalShippingRevenue), Colors.blue.shade700),
                const SizedBox(height: 7),
                _buildBreakdownRow('Estimasi Biaya Modal (HPP)', '- ${_AdminFinanceSnapshot.formatRp(fin.totalCostOfGoods)}', Colors.orange.shade800),
                const SizedBox(height: 7),
                _buildBreakdownRow('Keuntungan Bersih (Net Profit)', '+ ${_AdminFinanceSnapshot.formatRp(fin.totalNetProfit)}', Colors.green.shade700, bold: true),
                const Divider(height: 20),
                _buildBreakdownRow('Rata-rata per Transaksi (AOV)', _AdminFinanceSnapshot.formatRp(fin.averageOrderValue), primaryPurple, bold: true),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pemasukan per Metode Pembayaran',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF2E1C2B)),
                ),
                const SizedBox(height: 10),
                if (fin.revenueByPaymentMethod.isEmpty)
                  const Text('Belum ada transaksi pembayaran tercatat.', style: TextStyle(fontSize: 11.5, color: Colors.grey))
                else
                  ...fin.revenueByPaymentMethod.entries.map((entry) {
                    final pct = fin.totalGrossRevenue > 0 ? entry.value / fin.totalGrossRevenue : 0.0;
                    final cnt = fin.countByPaymentMethod[entry.key] ?? 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${entry.key} ($cnt trx)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Text(
                                _AdminFinanceSnapshot.formatRp(entry.value),
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: primaryPurple),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: pct,
                              minHeight: 6,
                              backgroundColor: const Color(0xFFF3E8F2),
                              valueColor: const AlwaysStoppedAnimation<Color>(primaryPurple),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: pink.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.storefront_rounded, size: 16, color: pink),
                          SizedBox(width: 6),
                          Text('Pick Up', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: darkPink)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _AdminFinanceSnapshot.formatRp(fin.pickupRevenue),
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                      ),
                      Text('${fin.pickupCount} pesanan', style: const TextStyle(fontSize: 10.5, color: Colors.grey)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.local_shipping_rounded, size: 16, color: Colors.orange),
                          SizedBox(width: 6),
                          Text('Delivery', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFC2410C))),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _AdminFinanceSnapshot.formatRp(fin.deliveryRevenue),
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                      ),
                      Text('${fin.deliveryCount} pesanan', style: const TextStyle(fontSize: 10.5, color: Colors.grey)),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8FC),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFEED3E8)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.warehouse_rounded, size: 18, color: primaryPurple),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Valuasi Aset & Potensi Laba Stok Gudang',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: primaryPurple),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildBreakdownRow('Total Modal Stok Tersedia', _AdminFinanceSnapshot.formatRp(fin.warehouseCostAsset), Colors.black87),
                const SizedBox(height: 6),
                _buildBreakdownRow('Potensi Nilai Jual (Omzet)', _AdminFinanceSnapshot.formatRp(fin.warehouseSellValue), primaryPurple, bold: true),
                const SizedBox(height: 6),
                _buildBreakdownRow('Proyeksi Keuntungan Stok', '+ ${_AdminFinanceSnapshot.formatRp(fin.warehousePotentialProfit)}', Colors.green.shade700, bold: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomeTransactions(_AdminFinanceSnapshot fin) {
    final list = fin.orderDetails.where((d) {
      if (_orderStatusFilter == 'Selesai') return d.order.status == 'Selesai';
      if (_orderStatusFilter == 'Proses') return d.order.status != 'Selesai';
      return true;
    }).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildFilterChip('Semua', _orderStatusFilter == 'Semua', () => setState(() => _orderStatusFilter = 'Semua')),
              const SizedBox(width: 8),
              _buildFilterChip('Selesai', _orderStatusFilter == 'Selesai', () => setState(() => _orderStatusFilter = 'Selesai')),
              const SizedBox(width: 8),
              _buildFilterChip('Proses', _orderStatusFilter == 'Proses', () => setState(() => _orderStatusFilter = 'Proses')),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: list.isEmpty
                ? const Center(
                    child: Text('Belum ada transaksi pemasukan pada filter ini', style: TextStyle(color: Colors.grey)),
                  )
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final d = list[index];
                      final ord = d.order;
                      final isDone = ord.status == 'Selesai';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${ord.orderNumber} • ${ord.customerName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: isDone ? Colors.green.shade50 : Colors.orange.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    ord.status,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: isDone ? Colors.green.shade700 : Colors.orange.shade800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${ord.paymentMethod} • ${ord.deliveryType} • ${_formatTime(ord.createdAt)}',
                              style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                            ),
                            const Divider(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Pemasukan', style: TextStyle(fontSize: 9.5, color: Colors.grey)),
                                      Text(
                                        _AdminFinanceSnapshot.formatRp(d.grossRevenue),
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: primaryPurple),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Modal (HPP)', style: TextStyle(fontSize: 9.5, color: Colors.grey)),
                                      Text(
                                        _AdminFinanceSnapshot.formatRp(d.costOfGoods),
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.orange.shade800),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text('Keuntungan', style: TextStyle(fontSize: 9.5, color: Colors.grey)),
                                      Text(
                                        '+${_AdminFinanceSnapshot.formatRp(d.netProfit)}',
                                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.green.shade700),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStockMutations() {
    final allLogs = AdminRepository.stockLogs;
    final filtered = _stockFilter == 'Semua'
        ? allLogs
        : allLogs.where((l) => l.type.toUpperCase() == _stockFilter).toList();
    final totalMasuk = allLogs.where((l) => l.type == 'MASUK').fold(0, (sum, l) => sum + l.quantity);
    final totalKeluar = allLogs.where((l) => l.type == 'KELUAR').fold(0, (sum, l) => sum + l.quantity);

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.arrow_downward, color: Colors.green, size: 16),
                          SizedBox(width: 4),
                          Text('Total Masuk', style: TextStyle(fontSize: 11, color: Colors.green)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('+$totalMasuk item', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.green)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.arrow_upward, color: Colors.red, size: 16),
                          SizedBox(width: 4),
                          Text('Total Keluar', style: TextStyle(fontSize: 11, color: Colors.red)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('-$totalKeluar item', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.red)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildFilterChip('Semua', _stockFilter == 'Semua', () => setState(() => _stockFilter = 'Semua')),
              const SizedBox(width: 8),
              _buildFilterChip('MASUK', _stockFilter == 'MASUK', () => setState(() => _stockFilter = 'MASUK')),
              const SizedBox(width: 8),
              _buildFilterChip('KELUAR', _stockFilter == 'KELUAR', () => setState(() => _stockFilter = 'KELUAR')),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('Belum ada riwayat mutasi stok', style: TextStyle(color: Colors.grey)))
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final log = filtered[index];
                      final isMasuk = log.type == 'MASUK';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: isMasuk ? Colors.green.shade50 : Colors.red.shade50,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isMasuk ? Icons.arrow_downward : Icons.arrow_upward,
                                color: isMasuk ? Colors.green : Colors.red,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(log.productName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 2),
                                  Text(log.note, style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Stok: ${log.previousStock} → ${log.newStock} • ${_formatTime(log.createdAt)}',
                                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: isMasuk ? Colors.green.shade100 : Colors.red.shade100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isMasuk ? '+${log.quantity}' : '-${log.quantity}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isMasuk ? Colors.green.shade800 : Colors.red.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String title, String value, String sub, IconData icon, MaterialColor color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: Colors.grey, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color.shade800),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9.5, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownRow(String label, String value, Color valueColor, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: bold ? const Color(0xFF2E1C2B) : Colors.black54,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            color: valueColor,
            fontWeight: bold ? FontWeight.bold : FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? primaryPurple : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? primaryPurple : Colors.grey.shade300),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: isSelected ? Colors.white : primaryPurple,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

// ============================================================================
// TAB 0: DASHBOARD RINGKASAN ADMIN (DENGAN RINGKASAN KEUANGAN & LABA LIVE)
// ============================================================================

class AdminDashboardTab extends StatelessWidget {
  final VoidCallback onNavigateToGudang;
  final VoidCallback onNavigateToOrders;
  final VoidCallback? onNavigateToKeuangan;

  const AdminDashboardTab({
    super.key,
    required this.onNavigateToGudang,
    required this.onNavigateToOrders,
    this.onNavigateToKeuangan,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AdminRepository.orderNotifier,
      builder: (context, _, _) {
        final prods = AdminRepository.products;
        final fin = _AdminFinanceSnapshot.compute();
        final totalStok = prods.fold(0, (sum, p) => sum + p.stock);
        final menipis = prods.where((p) => p.stock <= 5).toList();
        final activeOrders = AdminRepository.orders.where((o) => o.status != 'Selesai').toList();

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Dashboard Admin', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2E1C2B))),
                        Text('Pantau pemasukan, keuntungan & stok Parselin', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: const Icon(Icons.notifications_none, color: primaryPurple),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. Kartu Ringkasan Keuangan Utama (Pemasukan, Laba Bersih & Modal)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6B2D5C), Color(0xFF9C4B86)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: primaryPurple.withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Ringkasan Keuangan Toko',
                          style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                        if (onNavigateToKeuangan != null)
                          GestureDetector(
                            onTap: onNavigateToKeuangan,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('Detail Keuangan', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold)),
                                  SizedBox(width: 3),
                                  Icon(Icons.arrow_forward_ios_rounded, size: 10, color: Colors.white),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Total Pemasukan (Omzet)', style: TextStyle(color: Colors.white70, fontSize: 10)),
                              const SizedBox(height: 2),
                              Text(
                                _AdminFinanceSnapshot.formatRp(fin.totalGrossRevenue),
                                style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A).withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF86EFAC).withValues(alpha: 0.6)),
                          ),
                          child: Text(
                            'Margin ${fin.profitMarginPercent.toStringAsFixed(1)}%',
                            style: const TextStyle(color: Color(0xFFDCFCE7), fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Laba Bersih', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Color(0xFFDCFCE7), fontSize: 9.5)),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    _AdminFinanceSnapshot.formatRp(fin.totalNetProfit),
                                    style: const TextStyle(color: Color(0xFF86EFAC), fontSize: 12.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 28, color: Colors.white24, margin: const EdgeInsets.symmetric(horizontal: 6)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Modal (HPP)', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white70, fontSize: 9.5)),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    _AdminFinanceSnapshot.formatRp(fin.totalCostOfGoods),
                                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 28, color: Colors.white24, margin: const EdgeInsets.symmetric(horizontal: 6)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Hari Ini', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white70, fontSize: 9.5)),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    _AdminFinanceSnapshot.formatRp(fin.todayRevenue),
                                    style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Banner Pesanan Masuk
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: primaryPurple.withValues(alpha: 0.2)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: softPink,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.shopping_bag_rounded, color: primaryPurple, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${activeOrders.length} Pesanan Aktif Menunggu',
                            style: const TextStyle(color: Color(0xFF2E1C2B), fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Dana proses: ${_AdminFinanceSnapshot.formatRp(fin.inProgressRevenue)} • Selesai: ${fin.completedOrders} order',
                            style: const TextStyle(color: Colors.grey, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryPurple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      onPressed: onNavigateToOrders,
                      child: const Text('Orders', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                    ),
                  ],
                ),
              ),

              // 3. 4 Grid KPI Cards
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.4,
                children: [
                  _buildKpiCard('Dana Selesai (Cair)', _AdminFinanceSnapshot.formatRp(fin.completedRevenue), Icons.check_circle_outline, Colors.green),
                  _buildKpiCard('Rata-rata Transaksi', _AdminFinanceSnapshot.formatRp(fin.averageOrderValue), Icons.analytics_outlined, Colors.teal),
                  _buildKpiCard('Stok & SKU', '$totalStok pcs (${prods.length} SKU)', Icons.inventory_2_outlined, Colors.blue),
                  _buildKpiCard('Modal Aset Gudang', _AdminFinanceSnapshot.formatRp(fin.warehouseCostAsset), Icons.account_balance_wallet_outlined, Colors.orange),
                ],
              ),
              const SizedBox(height: 20),

              // 4. Peringatan Stok Menipis
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Perlu Restok Segera', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  TextButton(onPressed: onNavigateToGudang, child: const Text('Lihat Semua')),
                ],
              ),
              if (menipis.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(12)),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green, size: 20),
                      SizedBox(width: 8),
                      Text('Semua stok barang aman (> 5 pcs)', style: TextStyle(color: Colors.green, fontSize: 12)),
                    ],
                  ),
                )
              else
                ...menipis.map((p) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.shade100),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                          Text('Sisa ${p.stock} pcs', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                    )),
            ],
          ),
        );
      },
    );
  }

  Widget _buildKpiCard(String title, String value, IconData icon, MaterialColor color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(fontSize: 10, color: Colors.grey)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 5: PROFILE ADMIN
// ============================================================================

class AdminProfileTab extends StatelessWidget {
  const AdminProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = supabase.auth.currentUser;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Profil Admin', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 26,
                  backgroundColor: Color(0xFFF3D8F0),
                  child: Icon(Icons.admin_panel_settings, color: primaryPurple, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.userMetadata?['full_name'] ?? 'Admin Parselin',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user?.email ?? 'admin@parselin.com',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('Role: Administrator', style: TextStyle(fontSize: 10, color: primaryPurple, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MainScreen()),
                );
              },
              icon: const Icon(Icons.storefront),
              label: const Text('Lihat Toko (Tampilan Pembeli)'),
            ),
          ),
          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryPurple,
                side: const BorderSide(color: primaryPurple),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => _showVerifiedChangePasswordDialog(context),
              icon: const Icon(Icons.lock_reset),
              label: const Text('Ganti Password Akun Admin'),
            ),
          ),
          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: const BorderSide(color: Colors.redAccent),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () async {
                await supabase.auth.signOut();
                DemoAccount.clear();
                if (context.mounted) {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const MainScreen()),
                    (route) => false,
                  );
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('Keluar dari Akun Admin'),
            ),
          ),
        ],
      ),
    );
  }
}
