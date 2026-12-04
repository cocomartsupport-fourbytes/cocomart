import 'package:flutter/material.dart';
import 'package:copramart/core/theme/app_theme.dart';
import 'package:copramart/core/theme/theme_controller.dart';
import 'package:copramart/features/admin/screens/admin_page.dart';
import 'package:copramart/features/auth/screens/login_page.dart';
import 'package:copramart/features/auth/screens/register_page.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/dashboard/screens/home_page.dart';
import 'package:copramart/features/dashboard/screens/account_page.dart';
import 'package:copramart/features/marketplace/screens/locations_page.dart';
import 'package:copramart/features/marketplace/screens/live_listings_page.dart';
import 'package:copramart/features/marketplace/screens/price_tools_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeTheme();
  await auth.restoreSession();
  runApp(const MyApp());
}

final auth = AuthService();
final navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(valueListenable: themeMode, builder: (context, mode, _) => MaterialApp(
    debugShowCheckedModeBanner: false,
    navigatorKey: navigatorKey,
    title: 'CocoMart',
    theme: buildAppTheme(),
    darkTheme: buildDarkTheme(),
    themeMode: mode,
    initialRoute: auth.isAuthenticated
        ? auth.currentUser?.role == 'admin' ? '/admin' : '/home'
        : '/login',
    onGenerateRoute: (settings) {
      final Widget page = switch (settings.name) {
        '/register' => RegisterPage(auth: auth),
        '/offline-admin' => AuthService.isOffline
            ? RegisterPage(auth: auth, offlineAdminSetup: true)
            : LoginPage(auth: auth),
        '/home' =>
          auth.isAuthenticated ? HomePage(auth: auth) : LoginPage(auth: auth),
        '/farmers' => auth.isAuthenticated ? LiveListingsPage(auth: auth, type: 'product',
          initialQuery: (settings.arguments is Map ? (settings.arguments as Map)['query'] : null) as String?,
          openEditor: settings.arguments is Map && (settings.arguments as Map)['create'] == true) : LoginPage(auth: auth),
        '/demands' => auth.isAuthenticated ? LiveListingsPage(auth: auth, type: 'demand',
          initialQuery: (settings.arguments is Map ? (settings.arguments as Map)['query'] : null) as String?) : LoginPage(auth: auth),
        '/hauling' => auth.isAuthenticated ? LiveListingsPage(auth: auth, type: 'hauling',
          initialQuery: (settings.arguments is Map ? (settings.arguments as Map)['query'] : null) as String?) : LoginPage(auth: auth),
        '/prices' => auth.isAuthenticated ? PriceToolsPage(auth: auth) : LoginPage(auth: auth),
        '/locations' =>
          auth.isAuthenticated ? LocationsPage(auth: auth) : LoginPage(auth: auth),
        '/profile' =>
          auth.isAuthenticated
              ? AccountPage(
                  auth: auth,
                  onLogout: () {
                    auth.logout();
                    navigatorKey.currentState?.pushNamedAndRemoveUntil(
                      '/login',
                      (_) => false,
                    );
                  },
                )
              : LoginPage(auth: auth),
        '/admin' =>
          auth.isAuthenticated && auth.currentUser?.role == 'admin'
              ? AdminPage(
                  auth: auth,
                  onLogout: () {
                    auth.logout();
                    navigatorKey.currentState?.pushNamedAndRemoveUntil(
                      '/login',
                      (_) => false,
                    );
                  },
                )
              : LoginPage(auth: auth),
        _ => LoginPage(auth: auth),
      };
      return MaterialPageRoute<void>(builder: (_) => page, settings: settings);
    },
  ));
}
