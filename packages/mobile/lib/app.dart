import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/landing_screen.dart';
import 'screens/share_viewer_screen.dart';
import 'state/vault_provider.dart';

/// Global key so native deep-link callbacks can navigate without a BuildContext.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class CryptaVaultApp extends StatefulWidget {
  const CryptaVaultApp({super.key});

  @override
  State<CryptaVaultApp> createState() => _CryptaVaultAppState();
}

class _CryptaVaultAppState extends State<CryptaVaultApp> {
  static const MethodChannel _deeplink = MethodChannel(
    'com.cryptavault/deeplink',
  );

  String? _pendingLink;

  @override
  void initState() {
    super.initState();
    _deeplink.setMethodCallHandler(_handleMethodCall);
    // main.dart initialises VaultProvider before runApp, so by the first frame
    // the provider is ready and any cached deep link can be dispatched.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final queued = _pendingLink;
      if (queued != null) {
        _pendingLink = null;
        _openLink(queued);
      }
      String? link;
      try {
        link = await _deeplink.invokeMethod<String>('initialLink');
      } on PlatformException catch (_) {
        // Channel is unavailable (e.g. desktop/web); deep links are optional.
      }
      if (link != null && link.isNotEmpty && mounted) _openLink(link);
      try {
        await _deeplink.invokeMethod<void>('clearInitialLink');
      } on PlatformException catch (_) {
        // Nothing to clear on platforms without the native channel.
      }
    });
  }

  @override
  void dispose() {
    _deeplink.setMethodCallHandler(null);
    super.dispose();
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'link') {
      final link = call.arguments as String?;
      if (link != null && link.isNotEmpty) _openLink(link);
    }
    return null;
  }

  void _openLink(String link) {
    final nav = navigatorKey.currentState;
    if (nav == null) {
      _pendingLink = link;
      return;
    }
    nav.push(
      MaterialPageRoute(builder: (_) => ShareViewerScreen(initialLink: link)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final base = ThemeData.dark(useMaterial3: true);
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'CryptaVault',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        colorScheme: base.colorScheme.copyWith(
          primary: const Color(0xFF00D4FF),
          secondary: const Color(0xFF7C3AED),
          surface: const Color(0xFF0F1523),
        ),
        scaffoldBackgroundColor: const Color(0xFF080B11),
        cardTheme: const CardThemeData(
          color: Color(0xFF0F1523),
          margin: EdgeInsets.zero,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF121A2B),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0x22FFFFFF)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0x22FFFFFF)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF00D4FF)),
          ),
        ),
      ),
      home: Consumer<VaultProvider>(
        builder: (context, v, _) {
          if (v.status == VaultStatus.loading) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (v.status == VaultStatus.unlocked) return const HomeScreen();
          if (v.status == VaultStatus.anonymous) return const LandingScreen();
          return const AuthScreen();
        },
      ),
    );
  }
}
