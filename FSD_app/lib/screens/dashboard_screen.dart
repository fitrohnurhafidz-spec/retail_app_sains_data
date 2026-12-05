import 'package:flutter/material.dart';
import 'pos_screen.dart';
import 'inventory_screen.dart';
import 'analytics_screen.dart';
import '../services/supabase_service.dart';

const _kPrimary = Color(0xFF0277BD);

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  late final String _role;
  late final List<Widget> _pages;
  late final List<NavigationDestination> _destinations;

  @override
  void initState() {
    super.initState();
    _role = SupabaseService.instance.currentUserRole;
    _configureTabs();
  }

  void _configureTabs() {
    final pages = <Widget>[const POSScreen()];
    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.point_of_sale_outlined),
        selectedIcon: Icon(Icons.point_of_sale, color: _kPrimary),
        label: 'Kasir',
      ),
    ];

    // Stok: semua role bisa lihat; pengelolaan tergantung role
    pages.add(InventoryScreen(role: _role));
    destinations.add(const NavigationDestination(
      icon: Icon(Icons.inventory_2_outlined),
      selectedIcon: Icon(Icons.inventory_2, color: _kPrimary),
      label: 'Stok',
    ));

    // Laporan & Sains Data: Owner dan Admin
    if (_role == 'owner' || _role == 'admin') {
      pages.add(const AnalyticsScreen());
      destinations.add(const NavigationDestination(
        icon: Icon(Icons.bar_chart_outlined),
        selectedIcon: Icon(Icons.bar_chart, color: _kPrimary),
        label: 'Laporan',
      ));
    }

    _pages = pages;
    _destinations = destinations;
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedIndex >= _pages.length) _selectedIndex = 0;
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        backgroundColor: Colors.white,
        elevation: 8,
        shadowColor: Colors.black26,
        onDestinationSelected: (index) => setState(() => _selectedIndex = index),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: _destinations,
      ),
    );
  }
}
