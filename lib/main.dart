import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/app_nav.dart';
import 'core/local_database.dart';
import 'core/theme_controller.dart';
import 'features/club/club_provider.dart';
import 'features/club/club_repository.dart';
import 'features/auth/auth_provider.dart';
import 'features/auth/auth_repository.dart';
import 'features/auth/auth_screen.dart';
import 'features/marketplace/marketplace_provider.dart';
import 'features/marketplace/marketplace_repository.dart';
import 'features/weight/activity_provider.dart';
import 'features/weight/activity_repository.dart';
import 'features/weight/home_shell.dart';
import 'features/weight/profile_provider.dart';
import 'features/weight/weight_provider.dart';
import 'features/weight/weight_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await bootstrapLocalDatabase();
  await initializeDateFormatting('fr');
  await initializeDateFormatting('fr_FR');
  final auth = AuthProvider(AuthRepository());
  final theme = ThemeController();
  await auth.restore();
  await theme.restore();
  runApp(NutriLensApp(auth: auth, theme: theme));
}

ThemeData buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF10B981),
    secondary: const Color(0xFF6366F1),
    brightness: brightness,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: isDark ? scheme.surface : const Color(0xFFF8FAFC),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.bold,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: isDark ? scheme.surfaceContainerLow : Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: isDark
              ? scheme.outlineVariant.withValues(alpha: 0.2)
              : scheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark
          ? scheme.surfaceContainerHighest.withValues(alpha: 0.4)
          : scheme.surfaceContainerLowest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      elevation: 3,
      highlightElevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      elevation: 0,
      height: 68,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: scheme.primary,
          );
        }
        return TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant,
        );
      }),
    ),
  );
}

class NutriLensApp extends StatelessWidget {
  const NutriLensApp({super.key, required this.auth, required this.theme});

  final AuthProvider auth;
  final ThemeController theme;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider(create: (_) => AppNav()),
        ChangeNotifierProvider(
          create: (_) => WeightProvider(SqliteWeightRepository()),
        ),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(
          create: (_) => ActivityProvider(SqliteActivityRepository()),
        ),
        ChangeNotifierProvider(
          create: (_) => MarketplaceProvider(MarketplaceRepository()),
        ),
        ChangeNotifierProvider(create: (_) => ClubProvider(ClubRepository())),
      ],
      child: const _NutriLensMaterial(),
    );
  }
}

class _NutriLensMaterial extends StatelessWidget {
  const _NutriLensMaterial();

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<ThemeController>().mode;
    return MaterialApp(
      title: 'NutriLens',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: mode,
      home: const SessionBinder(child: _AppGate()),
    );
  }
}

class _AppGate extends StatelessWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.isSignedIn) return const AuthScreen();
    return const HomeShell();
  }
}

class SessionBinder extends StatefulWidget {
  const SessionBinder({super.key, required this.child});

  final Widget child;

  @override
  State<SessionBinder> createState() => _SessionBinderState();
}

class _SessionBinderState extends State<SessionBinder> {
  int? _seen;
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.watch<AuthProvider>().user?.id;
    if (!_started || id != _seen) {
      _started = true;
      _seen = id;
      WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
    }
  }

  Future<void> _sync() async {
    if (!mounted) return;
    context.read<AppNav>().open(AppSection.today);
    await context.read<ProfileProvider>().bindSession();
    if (!mounted) return;
    await context.read<WeightProvider>().bindSession();
    if (!mounted) return;
    await context.read<ActivityProvider>().bindSession();
    if (!mounted) return;
    await context.read<MarketplaceProvider>().bindSession();
    if (!mounted) return;
    await context.read<ClubProvider>().bindSession();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
