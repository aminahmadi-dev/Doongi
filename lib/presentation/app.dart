import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../application/state.dart';
import '../billing/billing.dart';
import '../localization/strings.dart';
import '../notifications/reminders.dart';
import 'dashboard.dart';
import 'groups.dart';
import 'guide.dart';
import 'settings.dart';

const tabs = ['home', 'groups', 'activity', 'reports', 'settings'];
const paths = ['/', '/groups', '/activity', '/reports', '/settings'];
const icons = [
  Icons.home_outlined,
  Icons.groups_outlined,
  Icons.receipt_long_outlined,
  Icons.bar_chart,
  Icons.settings_outlined,
];

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      ShellRoute(
        builder: (context, state, child) {
          final index = paths.indexOf(state.uri.path);
          return MainShell(index < 0 ? 1 : index, child);
        },
        routes: [
          GoRoute(path: '/', builder: (_, _) => const Dashboard()),
          GoRoute(
            path: '/groups',
            builder: (_, _) => const GroupsPage(),
            routes: [
              GoRoute(
                path: ':group',
                builder: (_, state) => GroupPage(
                  int.tryParse(state.pathParameters['group']!) ?? -1,
                ),
              ),
            ],
          ),
          GoRoute(path: '/activity', builder: (_, _) => const ActivityPage()),
          GoRoute(path: '/reports', builder: (_, _) => const ReportsPage()),
          GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
        ],
      ),
      GoRoute(path: '/guide', builder: (_, _) => const GuidePage()),
      GoRoute(path: '/export', builder: (_, _) => const ExpenseExportPage()),
      GoRoute(
        path: '/profile',
        builder: (_, state) =>
            ProfilePage(onboarding: state.uri.queryParameters['start'] == '1'),
      ),
    ],
    errorBuilder: (context, _) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => context.go('/'),
          child: Text(context.strings('home')),
        ),
      ),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
});

class DoongiApp extends ConsumerStatefulWidget {
  const DoongiApp({super.key});

  @override
  ConsumerState<DoongiApp> createState() => _DoongiAppState();
}

class _DoongiAppState extends ConsumerState<DoongiApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(offerProvider),
    );
    unawaited(
      Reminders.instance.cancelLegacyExpense().catchError((Object error) {
        debugPrint('Could not remove old expense reminder: $error');
      }),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  ThemeData theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xff00776b),
      brightness: brightness,
    );
    final data = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: brightness == Brightness.light
          ? Colors.white
          : Colors.black,
      cardTheme: CardThemeData(
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 4),
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant.withAlpha(125)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
      ),
    );
    return data.copyWith(
      textTheme: data.textTheme.apply(
        fontFamilyFallback: const ['Noto Sans Arabic', 'Geeza Pro', 'Tahoma'],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(ledgerProvider).value?.settings;
    final code = settings?['language'] as String?;
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      onGenerateTitle: (context) => context.strings('app'),
      locale: Locale(code ?? Strings.defaultLanguage),
      supportedLocales: Strings.supported,
      localizationsDelegates: const [
        Strings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: switch (settings?['theme']) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
    );
  }
}

class MainShell extends StatelessWidget {
  const MainShell(this.index, this.child, {super.key});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final detail = GoRouterState.of(context).uri.path.startsWith('/groups/');
    return Scaffold(
      appBar: AppBar(
        title: Text(
          s(index == 0 ? 'app' : tabs[index]),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        leading: detail
            ? BackButton(onPressed: () => context.go('/groups'))
            : null,
        actions: [
          IconButton(
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: s('profile'),
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      body: SafeArea(top: false, bottom: false, child: child),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => context.go(paths[i]),
        destinations: [
          for (var i = 0; i < tabs.length; i++)
            NavigationDestination(icon: Icon(icons[i]), label: s(tabs[i])),
        ],
      ),
    );
  }
}
