import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'utils/desktop_window.dart'
    if (dart.library.html) 'utils/desktop_window_stub.dart';
import 'routes/app_routes.dart';
import 'core/localization/locale_provider.dart';
import 'theme/app_theme.dart';
import 'theme/theme_provider.dart';
import 'services/supabase_service.dart';
import 'services/connectivity_service.dart';
import 'utils/environment.dart';
import 'services/home_widget_service.dart';
import 'widgets/app_splash.dart';

import 'features/notification/services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configure desktop window (no-op on web/mobile)
  await configureDesktopWindow();
  await ThemeModeNotifier.preload();
  HomeWidgetService.start(); // catch the widget's "+ Catat" from the first intent on

  runApp(ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> {
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    try {
      await NotificationService.setLocalTimezone();

      // Initialize environment variables first (must be sequential)
      await Environment.initialize();

      // Validate environment configuration
      if (!Environment.validateConfig()) {
        if (kDebugMode) {
          print('⚠️ Environment configuration validation failed');
          print('📝 Please check your .env file configuration');
        }
      }

      // Initialize Supabase after environment is loaded
      try {
        await SupabaseService.initialize(
          url: Environment.supabaseUrl,
          anonKey: Environment.supabaseAnonKey,
        );
        if (kDebugMode) {
          print('✅ Supabase initialized successfully');
        }
      } catch (e) {
        if (kDebugMode) {
          print('❌ Failed to initialize Supabase: $e');
          print('📝 Please configure your Supabase credentials in .env file');
        }
        // Continue anyway for demo purposes
      }

      // Initialize platform-specific services in background (non-blocking)
      // Skip on web to avoid channel buffer warnings
      if (!kIsWeb) {
        // Initialize Notification Service (CRITICAL on mobile/desktop)
        NotificationService.initialize(navigatorKey: rootNavigatorKey)
            .then((_) {
              if (kDebugMode) {
                print('✅ Notification Service initialized');
              }
            })
            .catchError((e) {
              if (kDebugMode) {
                print('❌ Failed to initialize notifications: $e');
              }
            });

        // Initialize connectivity monitoring (deferred, non-blocking)
        ConnectivityService()
            .initialize()
            .then((_) {
              if (kDebugMode) {
                print('✅ Connectivity service initialized');
              }
            })
            .catchError((e) {
              if (kDebugMode) {
                print('❌ Failed to initialize connectivity service: $e');
              }
            });
      }
    } catch (e) {
      if (kDebugMode) {
        print('❌ Critical initialization error: $e');
      }
      // Continue to show app even with initialization errors
    }

    if (mounted) {
      setState(() {
        _isInitialized = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final accent = ref.watch(accentProvider);
    if (!_isInitialized) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(accent),
        darkTheme: AppTheme.dark(accent),
        themeMode: themeMode,
        home: const AppSplash(),
      );
    }

    final router = ref.watch(routerProvider);
    final localeState = ref.watch(appLocaleProvider);

    return MaterialApp.router(
      title: 'Finoteku',
      theme: AppTheme.light(accent),
      darkTheme: AppTheme.dark(accent),
      themeMode: themeMode,
      routerConfig: router,
      // wide window (desktop): one centred column like the phone layout instead of rows
      // stretched edge to edge; MediaQuery gets the column width so layouts agree
      builder: (context, child) => ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: LayoutBuilder(
              builder: (context, c) => MediaQuery(
                data: MediaQuery.of(context).copyWith(size: Size(c.maxWidth, c.maxHeight)),
                child: child!,
              ),
            ),
          ),
        ),
      ),
      locale: localeState.effectiveLocale,
      supportedLocales: const [Locale('en'), Locale('id')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
