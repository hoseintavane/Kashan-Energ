import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'admin.dart';
import 'screens.dart';
import 'state.dart';

Future<void> main() async {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    FlutterError.onError = (d) => FlutterError.presentError(d);
    ErrorWidget.builder = (d) => const Material(child: Center(child: Padding(padding: EdgeInsets.all(24), child: Text('مشکلی در نمایش این بخش پیش آمد. لطفاً به صفحه‌ی قبل برگردید.', textAlign: TextAlign.center))));
    final store = Store();
    await store.init();
    runApp(KashanEnergyApp(AppState(store)));
  }, (e, s) {
    debugPrint('خطای کنترل‌نشده در برنامه: $e');
    debugPrintStack(stackTrace: s);
  });
}

class KashanEnergyApp extends StatefulWidget {
  final AppState s;
  const KashanEnergyApp(this.s, {super.key});
  @override
  State<KashanEnergyApp> createState() => _KashanEnergyAppState();
}

class _KashanEnergyAppState extends State<KashanEnergyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      unawaited(widget.s.flush());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  ThemeData _theme(Color seed, Brightness b) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: b).copyWith(secondary: const Color(0xFFF5C84C), error: const Color(0xFFE5484D)),
        appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, scrolledUnderElevation: 0, elevation: 0),
        scaffoldBackgroundColor: Colors.transparent,
        pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: ZoomPageTransitionsBuilder()}),
      );

  @override
  Widget build(BuildContext context) => Scope(
        notifier: widget.s,
        child: Builder(builder: (c) {
          final a = Scope.of(c);
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'انرژی کاشان',
            locale: const Locale('fa', 'IR'),
            supportedLocales: const [Locale('fa', 'IR')],
            localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
            theme: _theme(a.seed, Brightness.light),
            darkTheme: _theme(a.seed, Brightness.dark),
            themeMode: a.dark ? ThemeMode.dark : ThemeMode.light,
            builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(a.scale)), child: child!),
            home: !a.onboarded
                ? const Onboarding()
                : !a.signedIn
                    ? const AuthPage()
                    : a.showWelcome
                        ? WelcomePage(name: a.name, isAdmin: a.isAdmin)
                        : a.isAdmin
                            ? const AdminShell()
                            : const Shell(),
          );
        }),
      );
}
