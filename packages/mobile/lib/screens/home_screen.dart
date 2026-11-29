import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/preferences_service.dart';
import '../state/vault_provider.dart';
import 'academy_screen.dart';
import 'catalog_screen.dart';
import 'dashboard_screen.dart';
import 'settings_screen.dart';
import 'shares_screen.dart';
import 'status_screen.dart';
import 'vault_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const int _sharesIndex = 2;
  static const int _destinationCount = 7;

  int _index = 0;
  Timer? _autoLockTimer;

  @override
  void initState() {
    super.initState();
    // Check on a coarse interval; the preference is re-read on every tick so
    // changes made in Settings take effect without restarting the app.
    _autoLockTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _checkAutoLock(),
    );
  }

  @override
  void dispose() {
    _autoLockTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkAutoLock() async {
    if (!mounted) return;
    final v = context.read<VaultProvider>();
    if (v.status != VaultStatus.unlocked) return;
    final minutes = await PreferencesService.getAutoLockMinutes();
    if (!mounted || minutes <= 0) return;
    final last = v.lastActivity;
    if (last == null) return;
    if (DateTime.now().difference(last) >= Duration(minutes: minutes)) {
      v.lock();
    }
  }

  void _select(int index) {
    if (index < 0 || index >= _destinationCount) return;
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VaultProvider>();
    final pages = <Widget>[
      DashboardScreen(onNavigate: _select),
      VaultScreen(onShare: () => _select(_sharesIndex)),
      const SharesScreen(),
      const StatusScreen(),
      const SettingsScreen(),
      const CatalogScreen(),
      const AcademyScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF080B11),
        title: const Text('CryptaVault'),
        actions: [
          if (v.currentWorkspace != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(
                child: Text(
                  v.currentWorkspace!.name,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ),
          Semantics(
            label: 'Lock',
            child: IconButton(
              icon: const Icon(Icons.lock_outline),
              onPressed: v.lock,
              tooltip: 'Lock',
            ),
          ),
        ],
      ),
      // Any interaction counts as activity, including scrolling/panning.
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: v.touch,
        onPanDown: (_) => v.touch(),
        child: pages[_index],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            label: 'Vault',
          ),
          NavigationDestination(
            icon: Icon(Icons.share_outlined),
            label: 'Shares',
          ),
          NavigationDestination(
            icon: Icon(Icons.monitor_heart_outlined),
            label: 'Status',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Settings',
          ),
          NavigationDestination(
            icon: Icon(Icons.library_books_outlined),
            label: 'Catalog',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            label: 'Academy',
          ),
        ],
      ),
    );
  }
}
