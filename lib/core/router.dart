import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_screens.dart';
import '../features/home/home_shell.dart';
import '../features/inventory/inventory_screens.dart';
import '../features/masters/masters_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/products/products_screens.dart';
import '../features/profile/profile_screen.dart';
import '../features/purchases/purchases_screens.dart';
import '../features/reports/reports_screen.dart';
import '../features/sales/sales_screens.dart';
import 'providers.dart';
import 'repo.dart';
import 'utils.dart';
import 'widgets.dart';

const _authPaths = {'/login', '/register', '/forgot'};

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authProvider, (_, __) => refresh.value++);
  ref.listen(profileProvider, (_, __) => refresh.value++);
  void bump() => refresh.value++;
  Repo.registering.addListener(bump);
  ref.onDispose(() {
    Repo.registering.removeListener(bump);
    refresh.dispose();
  });

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final profile = ref.read(profileProvider);
      final loc = state.matchedLocation;
      if (auth.isLoading) return loc == '/splash' ? null : '/splash';
      if (auth.value == null) return _authPaths.contains(loc) ? null : '/login';
      if (profile.isLoading || Repo.registering.value) return loc == '/splash' ? null : '/splash';
      if (profile.hasError) return loc == '/splash' ? null : '/splash';
      final p = profile.value;
      if (p == null) {
        return loc == '/setup' ? null : '/setup';
      }
      if (p['isActive'] == false) return loc == '/splash' ? null : '/splash';
      if (_authPaths.contains(loc) || loc == '/splash' || loc == '/setup') return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (c, s) => const SplashScreen()),
      GoRoute(path: '/setup', builder: (c, s) => const SetupScreen()),
      GoRoute(path: '/login', builder: (c, s) => const LoginScreen()),
      GoRoute(path: '/register', builder: (c, s) => const RegisterScreen()),
      GoRoute(path: '/forgot', builder: (c, s) => const ForgotScreen()),
      GoRoute(path: '/', builder: (c, s) => const HomeShell()),
      GoRoute(path: '/products/edit', builder: (c, s) => ProductFormScreen(product: s.extra as M?)),
      GoRoute(path: '/categories', builder: (c, s) => const MasterScreen(col: 'categories')),
      GoRoute(path: '/suppliers', builder: (c, s) => const MasterScreen(col: 'suppliers')),
      GoRoute(path: '/purchases', builder: (c, s) => const PurchasesScreen()),
      GoRoute(path: '/purchases/new', builder: (c, s) => const NewPurchaseScreen()),
      GoRoute(path: '/sales/new', builder: (c, s) => const PosScreen()),
      GoRoute(path: '/stock', builder: (c, s) => const StockScreen()),
      GoRoute(path: '/stock/history', builder: (c, s) => const StockHistoryScreen()),
      GoRoute(path: '/reports', builder: (c, s) => const ReportsScreen()),
      GoRoute(path: '/notifications', builder: (c, s) => const NotificationsScreen()),
      GoRoute(path: '/profile', builder: (c, s) => const ProfileScreen()),
    ],
  );
});

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _slow = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final p = profileAsync.value;
    final err = profileAsync.error;
    final blocked = p != null && p['isActive'] == false;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.inventory_2_rounded, size: 64),
            const SizedBox(height: 12),
            const Text('StockWise', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 20),
            if (blocked)
              const Text('Your account has been deactivated.')
            else if (err != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Connection error: ${errText(err)}\nCheck your connection or Firebase Firestore configuration.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => ref.invalidate(profileProvider), child: const Text('Retry')),
            ] else ...[
              const CircularProgressIndicator(),
              if (_slow) ...[
                const SizedBox(height: 16),
                const Text(
                  'Still connecting… Check your internet connection and that the Firestore database exists in your Firebase project.',
                  textAlign: TextAlign.center,
                ),
                TextButton(onPressed: () => ref.invalidate(profileProvider), child: const Text('Retry')),
              ],
            ],
            const SizedBox(height: 12),
            TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Sign out')),
          ]),
        ),
      ),
    );
  }
}
