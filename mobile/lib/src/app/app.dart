import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/login_screen.dart';
import '../features/home/account_screen.dart';
import '../features/management/management_screen.dart';
import '../features/orders/orders_screen.dart';
import '../features/pos/pos_screen.dart';
import '../features/recipes/recipe_screen.dart';
import '../features/reports/reports_screen.dart';
import '../data/api/api_client.dart';
import '../data/realtime_service.dart';
import 'providers.dart';
import 'session_controller.dart';
import 'state_providers.dart';
import 'device_clock.dart';

final backgroundSyncSetupErrorProvider = Provider<String?>((ref) => null);

final appRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(
    authControllerProvider.select(
      (state) => (ready: state.ready, session: state.session),
    ),
  );
  final router = GoRouter(
    initialLocation: auth.session == null ? '/login' : '/pos',
    redirect: (context, state) {
      final session = auth.session;
      final location = state.matchedLocation;
      if (session == null && location != '/login') return '/login';
      if (session != null && location == '/login') return '/pos';
      if (location == '/management' &&
          session != null &&
          session.role != 'admin' &&
          session.role != 'super_admin') {
        return '/pos';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/pos', builder: (context, state) => const PosScreen()),
          GoRoute(
            path: '/recipes',
            builder: (context, state) => const RecipeScreen(),
          ),
          GoRoute(
            path: '/orders',
            builder: (context, state) => const OrdersScreen(),
          ),
          GoRoute(
            path: '/reports',
            builder: (context, state) => const ReportsScreen(),
          ),
          GoRoute(
            path: '/management',
            builder: (context, state) => const ManagementScreen(),
          ),
          GoRoute(
            path: '/account',
            builder: (context, state) => const AccountScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class JouCoffeeApp extends ConsumerStatefulWidget {
  const JouCoffeeApp({super.key});

  @override
  ConsumerState<JouCoffeeApp> createState() => _JouCoffeeAppState();
}

class _JouCoffeeAppState extends ConsumerState<JouCoffeeApp> {
  static const Color _brandDark = Color(0xff8b4513);
  static const Color _accentPeach = Color(0xffffdcc8);
  static const Color _background = Color(0xfff2efea);
  static const Color _surface = Color(0xffffffff);
  static const Color _border = Color(0xffe6dfd6);
  static const Color _menuName = Color(0xff7c4a22);
  static const Color _textMain = Color(0xff1f1c17);
  static const Color _textMuted = Color(0xff9b908e);
  static const Color _price = Color(0xffa8552b);
  static const Color _dangerText = Color(0xffb3261e);
  static const Color _navigationBackground = Color(0xfffce9e2);
  static const Color _navigationIndicator = Color(0xfff6e3c2);

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authControllerProvider.notifier).restore());
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: _brandDark,
          brightness: Brightness.light,
          primary: _brandDark,
          secondary: _accentPeach,
          tertiary: _price,
          surface: _surface,
          error: _dangerText,
        ).copyWith(
          onPrimary: Colors.white,
          onSecondary: _menuName,
          onSurface: _textMain,
          onSurfaceVariant: _textMuted,
          primaryContainer: _accentPeach,
          onPrimaryContainer: _menuName,
          secondaryContainer: _accentPeach,
          onSecondaryContainer: _menuName,
          outline: _border,
          outlineVariant: _border,
        );
    if (!auth.ready) {
      return MaterialApp(
        theme: ThemeData(colorScheme: scheme, useMaterial3: true),
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    return MaterialApp.router(
      title: 'Jou Coffee POS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: _background,
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            color: _textMain,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
          titleLarge: TextStyle(
            color: _menuName,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: TextStyle(
            color: _textMain,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
          bodyLarge: TextStyle(color: _textMain, fontSize: 15),
          bodyMedium: TextStyle(color: _textMain, fontSize: 15),
          bodySmall: TextStyle(color: _textMuted, fontSize: 13),
          labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ).apply(fontSizeDelta: 2),
        cardTheme: CardThemeData(
          color: _surface,
          margin: EdgeInsets.zero,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _border),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _brandDark,
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 48),
            textStyle: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: _brandDark,
            side: const BorderSide(color: _border),
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: _surface,
          selectedColor: _accentPeach,
          side: const BorderSide(color: _border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          labelStyle: const TextStyle(color: _textMain),
          secondaryLabelStyle: const TextStyle(
            color: _menuName,
            fontWeight: FontWeight.w700,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: _brandDark),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(foregroundColor: _brandDark),
        ),
        navigationRailTheme: const NavigationRailThemeData(
          selectedIconTheme: IconThemeData(color: _brandDark),
          selectedLabelTextStyle: TextStyle(
            color: _brandDark,
            fontWeight: FontWeight.w700,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: _navigationBackground,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          indicatorColor: _navigationIndicator,
          iconTheme: WidgetStateProperty.resolveWith((states) {
            return IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? _brandDark
                  : _textMuted,
            );
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            return TextStyle(
              color: states.contains(WidgetState.selected)
                  ? _textMain
                  : _textMuted,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w400,
            );
          }),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _background,
          surfaceTintColor: Colors.transparent,
          foregroundColor: _textMain,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _brandDark, width: 2),
          ),
          labelStyle: const TextStyle(
            color: _textMain,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          hintStyle: const TextStyle(color: _textMuted, fontSize: 17),
        ),
      ),
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  StreamSubscription<RealtimeEvent>? _realtimeSubscription;
  RealtimeService? _realtimeService;
  ProviderSubscription<AppSession?>? _sessionSubscription;
  Timer? _realtimeRefreshTimer;
  bool _realtimeConnected = false;
  bool _isSyncing = false;

  static const _allDestinations = [
    _Destination(
      'POS',
      '/pos',
      Icons.point_of_sale_outlined,
      Icons.point_of_sale,
    ),
    _Destination(
      'Resep',
      '/recipes',
      Icons.menu_book_outlined,
      Icons.menu_book,
    ),
    _Destination(
      'Pesanan',
      '/orders',
      Icons.receipt_long_outlined,
      Icons.receipt_long,
    ),
    _Destination(
      'Laporan',
      '/reports',
      Icons.bar_chart_outlined,
      Icons.bar_chart,
    ),
    _Destination(
      'Kelola',
      '/management',
      Icons.inventory_2_outlined,
      Icons.inventory_2,
    ),
    _Destination(
      'Akun',
      '/account',
      Icons.account_circle_outlined,
      Icons.account_circle,
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      results,
    ) {
      if (results.any((result) => result != ConnectivityResult.none)) {
        unawaited(_syncPendingOrders(showResult: false));
      }
    });
    _sessionSubscription = ref.listenManual(
      authControllerProvider.select((state) => state.session),
      (previous, next) {
        final token = next?.accessToken;
        if (token != null && token.isNotEmpty) {
          _realtimeService?.updateAccessToken(token);
        }
      },
    );
    Future.microtask(_connectRealtime);
    Future.microtask(() => _syncPendingOrders(showResult: false));
    _realtimeRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      if (_realtimeConnected) return;
      final connected =
          ref.read(connectivityStatusProvider).asData?.value ?? false;
      if (!connected) return;
      _invalidateRealtimeData();
    });
  }

  void _connectRealtime() {
    final session = ref.read(authControllerProvider).session;
    if (session == null || session.isOffline) return;
    final baseUrl = ref.read(apiClientProvider).dio.options.baseUrl;
    final uri = Uri.parse(baseUrl);
    final service = RealtimeService(
      '${uri.scheme}://${uri.authority}',
      accessToken: session.accessToken,
    );
    _realtimeService = service;
    _realtimeSubscription = service.events.listen((event) {
      if (!mounted) return;
      if (event.name == 'connection' || event.name == 'connection_error') {
        setState(() => _realtimeConnected = event.connected ?? false);
        if (event.connected == true) {
          _invalidateRealtimeData();
        }
      }
      if (event.name == 'qr_order_pending') {
        ref.invalidate(pendingQrOrdersProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ada pesanan QR baru menunggu persetujuan.'),
          ),
        );
      }
      if (event.name == 'order_created' ||
          event.name == 'order_status_updated' ||
          event.name == 'order_approved' ||
          event.name == 'order_rejected' ||
          event.name == 'order_voided' ||
          event.name == 'data_changed') {
        _invalidateRealtimeData();
      }
      if (event.name == 'qris_payment_received') {
        _invalidateRealtimeData();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pembayaran QRIS berhasil dikonfirmasi.'),
          ),
        );
      }
      if (event.name == 'order_status_updated' ||
          event.name == 'order_approved' ||
          event.name == 'order_rejected') {
        ref.invalidate(pendingQrOrdersProvider);
      }
    });
  }

  @override
  void dispose() {
    _realtimeRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
    _realtimeSubscription?.cancel();
    _sessionSubscription?.close();
    _realtimeService?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _invalidateRealtimeData();
      unawaited(_syncPendingOrders(showResult: false));
    }
  }

  Future<void> _syncPendingOrders({required bool showResult}) async {
    if (_isSyncing) return;
    if (mounted) setState(() => _isSyncing = true);
    try {
      final count = await ref.read(posRepositoryProvider).syncPendingOrders();
      ref.invalidate(pendingOrdersProvider);
      if (count > 0) ref.invalidate(reportDataProvider);
      if (showResult && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              count == 0
                  ? 'Tidak ada pesanan yang menunggu sinkronisasi.'
                  : '$count pesanan berhasil disinkronkan.',
            ),
          ),
        );
      }
    } on Exception catch (error) {
      ref.invalidate(pendingOrdersProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sinkronisasi gagal: ${apiErrorMessage(error)}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  void _invalidateRealtimeData() {
    ref.invalidate(posCatalogProvider);
    ref.invalidate(pendingOrdersProvider);
    ref.invalidate(pendingQrOrdersProvider);
    ref.invalidate(reportDataProvider);
    ref.invalidate(expenseReportProvider);
    ref.invalidate(accountDataProvider);
  }

  Future<void> _selectOutlet(
    String outletId,
    List<Map<String, dynamic>> outlets,
  ) async {
    final session = ref.read(authControllerProvider).session;
    if (session == null || session.isOffline) return;
    if ((await ref.read(appDatabaseProvider).getPendingOrders()).isNotEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sinkronkan pesanan tertunda sebelum pindah outlet.'),
          ),
        );
      }
      return;
    }

    final selectedOutlet = outlets.firstWhere(
      (outlet) => outlet['id'] == outletId,
    );
    if (session.outletId == outletId) return;
    try {
      await ref
          .read(authControllerProvider.notifier)
          .selectOutlet(outletId, selectedOutlet['name'] as String);
      await ref.read(appDatabaseProvider).clearCachedCatalog();
      _invalidateRealtimeData();
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memilih outlet: ${apiErrorMessage(error)}'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final isAdmin =
        auth.session?.role == 'admin' || auth.session?.role == 'super_admin';
    final isCashier = auth.session?.role == 'kasir';
    final isSuperAdmin = auth.session?.role == 'super_admin';
    final outlets = isSuperAdmin
        ? ref.watch(outletsProvider).asData?.value ?? const []
        : const <Map<String, dynamic>>[];
    final selectedOutlet = outlets.where(
      (outlet) => outlet['id'] == auth.session?.outletId,
    );
    final selectedOutletName = selectedOutlet.isEmpty
        ? auth.session?.outletName
        : selectedOutlet.first['name'] as String;
    final destinations = _allDestinations.where((item) {
      if (item.path == '/management') return isAdmin;
      if (item.path == '/recipes') return isCashier;
      return true;
    }).toList();
    final currentPath = GoRouterState.of(context).uri.path;
    var selectedIndex = destinations.indexWhere(
      (item) => item.path == currentPath,
    );
    if (selectedIndex < 0) selectedIndex = 0;
    final pending = ref.watch(pendingOrdersProvider).asData?.value ?? const [];
    final pendingQrCount =
        ref.watch(pendingQrOrdersProvider).asData?.value.length ?? 0;
    final hasNetwork = ref.watch(connectivityStatusProvider).asData?.value;
    final backgroundSyncError = ref.watch(backgroundSyncSetupErrorProvider);
    final isCompact = MediaQuery.sizeOf(context).width < 820;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            Icon(Icons.coffee, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Jou Coffee',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                      fontSize: 20,
                    ),
                  ),
                  if (selectedOutletName != null)
                    Text(
                      selectedOutletName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            if (!isCompact) ...[
              const SizedBox(width: 12),
              if (pending.isNotEmpty)
                Chip(
                  avatar: const Icon(Icons.sync, size: 16),
                  label: Text('${pending.length} menunggu'),
                  visualDensity: VisualDensity.compact,
                  side: BorderSide.none,
                ),
              const SizedBox(width: 8),
              if (backgroundSyncError != null)
                Tooltip(
                  message: backgroundSyncError,
                  child: const Icon(Icons.warning_amber, color: Colors.orange),
                ),
              Tooltip(
                message: hasNetwork == false
                    ? 'Perangkat tidak terhubung ke jaringan'
                    : hasNetwork == true
                    ? 'Perangkat terhubung ke jaringan'
                    : 'Memeriksa koneksi jaringan',
                child: Icon(
                  hasNetwork == false ? Icons.wifi_off : Icons.wifi,
                  size: 17,
                  color: hasNetwork == true ? Colors.green : Colors.grey,
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: _realtimeConnected
                    ? 'Pembaruan realtime aktif'
                    : 'Pembaruan realtime tidak aktif',
                child: Icon(
                  Icons.sync,
                  size: 17,
                  color: _realtimeConnected ? Colors.green : Colors.grey,
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (isSuperAdmin)
            PopupMenuButton<String>(
              tooltip: auth.session?.isOffline == true
                  ? 'Pemilihan outlet perlu koneksi'
                  : 'Pilih outlet',
              enabled: auth.session?.isOffline != true && outlets.isNotEmpty,
              onSelected: (outletId) => _selectOutlet(outletId, outlets),
              itemBuilder: (context) => [
                for (final outlet in outlets)
                  PopupMenuItem(
                    value: outlet['id'] as String,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            outlet['name'] as String,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (outlet['id'] == auth.session?.outletId)
                          const Icon(Icons.check, size: 18),
                      ],
                    ),
                  ),
              ],
              icon: const Icon(Icons.store_outlined),
            ),
          if (backgroundSyncError != null)
            Tooltip(
              message: backgroundSyncError,
              child: const Icon(Icons.warning_amber, color: Colors.orange),
            ),
          IconButton(
            tooltip: 'Sinkronkan pesanan tertunda',
            onPressed: _isSyncing
                ? null
                : () => _syncPendingOrders(showResult: true),
            icon: Badge(
              isLabelVisible: pending.isNotEmpty,
              label: Text('${pending.length}'),
              child: _isSyncing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      hasNetwork == false ? Icons.sync_disabled : Icons.sync,
                      color: hasNetwork == false
                          ? Theme.of(context).colorScheme.onSurfaceVariant
                          : Theme.of(context).colorScheme.primary,
                    ),
            ),
          ),
          if (!isCompact && auth.session != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  auth.session!.name,
                  style: const TextStyle(fontSize: 15),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.only(right: isCompact ? 8 : 16),
            child: Center(child: DeviceClock(compact: isCompact)),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 820) {
            return Row(
              children: [
                NavigationRail(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: (index) =>
                      context.go(destinations[index].path),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final item in destinations)
                      NavigationRailDestination(
                        icon: item.path == '/orders' && pendingQrCount > 0
                            ? Badge(
                                label: Text('$pendingQrCount'),
                                child: Icon(item.icon),
                              )
                            : Icon(item.icon),
                        selectedIcon:
                            item.path == '/orders' && pendingQrCount > 0
                            ? Badge(
                                label: Text('$pendingQrCount'),
                                child: Icon(item.selectedIcon),
                              )
                            : Icon(item.selectedIcon),
                        label: Text(item.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: widget.child),
              ],
            );
          }
          return widget.child;
        },
      ),
      bottomNavigationBar: MediaQuery.sizeOf(context).width < 820
          ? NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) =>
                  context.go(destinations[index].path),
              destinations: [
                for (final item in destinations)
                  NavigationDestination(
                    icon: item.path == '/orders' && pendingQrCount > 0
                        ? Badge(
                            label: Text('$pendingQrCount'),
                            child: Icon(item.icon),
                          )
                        : Icon(item.icon),
                    selectedIcon: item.path == '/orders' && pendingQrCount > 0
                        ? Badge(
                            label: Text('$pendingQrCount'),
                            child: Icon(item.selectedIcon),
                          )
                        : Icon(item.selectedIcon),
                    label: item.label,
                  ),
              ],
            )
          : null,
    );
  }
}

class _Destination {
  const _Destination(this.label, this.path, this.icon, this.selectedIcon);

  final String label;
  final String path;
  final IconData icon;
  final IconData selectedIcon;
}
