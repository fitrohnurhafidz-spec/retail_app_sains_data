import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'pos_screen.dart';
import 'inventory_screen.dart';
import 'analytics_screen.dart';
import '../services/supabase_service.dart';

const _kPrimary = Color(0xFF0277BD);
const _kAccent = Color(0xFF01579B);

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  late String _role;
  late List<Widget> _pages;
  late List<NavigationDestination> _destinations;

  @override
  void initState() {
    super.initState();
    _role = SupabaseService.instance.currentUserRole;
    _configureTabs();
    _syncRole();
  }

  Future<void> _syncRole() async {
    final syncedRole = await SupabaseService.instance.fetchCurrentUserRole();
    if (!mounted || syncedRole == _role) return;
    setState(() {
      _role = syncedRole;
      _configureTabs();
    });
  }

  bool get _isAdminOrOwner => _role == 'owner' || _role == 'admin';

  String get _roleBadgeLabel {
    if (_role == 'owner') return 'Pemilik Toko';
    if (_role == 'admin') return 'Admin / Pemilik';
    return 'Kasir';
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

    // Stok: semua role bisa lihat; pengelolaan (tambah/edit/restock/min stok) hanya Admin/Pemilik
    pages.add(InventoryScreen(role: _role));
    destinations.add(const NavigationDestination(
      icon: Icon(Icons.inventory_2_outlined),
      selectedIcon: Icon(Icons.inventory_2, color: _kPrimary),
      label: 'Stok',
    ));

    // Dashboard Pemilik Toko, ML & Gemini AI: hanya Owner dan Admin
    if (_isAdminOrOwner) {
      pages.add(const AnalyticsScreen());
      destinations.add(const NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard, color: _kPrimary),
        label: 'Dashboard',
      ));
    }

    _pages = pages;
    _destinations = destinations;
    if (_selectedIndex >= _pages.length) _selectedIndex = 0;
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedIndex >= _pages.length) _selectedIndex = 0;
    final userEmail = SupabaseService.instance.currentUser?.email ?? '';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        if (isWide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (index) =>
                      setState(() => _selectedIndex = index),
                  extended: constraints.maxWidth >= 1150,
                  minExtendedWidth: 215,
                  backgroundColor: Colors.white,
                  indicatorColor: Colors.lightBlue.withValues(alpha: 0.16),
                  leading: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _kPrimary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.point_of_sale_rounded,
                            color: _kPrimary,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _isAdminOrOwner
                                ? const Color(0xFFE1F5FE)
                                : const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _roleBadgeLabel,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _isAdminOrOwner
                                  ? _kAccent
                                  : const Color(0xFF1B5E20),
                            ),
                          ),
                        ),
                        if (constraints.maxWidth >= 1150 &&
                            userEmail.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          SizedBox(
                            width: 185,
                            child: Text(
                              userEmail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  trailing: Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: IconButton(
                          tooltip: 'Keluar',
                          icon: const Icon(Icons.logout_rounded,
                              color: Color(0xFFB71C1C)),
                          onPressed: () async {
                            await SupabaseService.instance.client.auth
                                .signOut();
                          },
                        ),
                      ),
                    ),
                  ),
                  destinations: _destinations
                      .map(
                        (d) => NavigationRailDestination(
                          icon: d.icon,
                          selectedIcon: d.selectedIcon ?? d.icon,
                          label: Text(
                            d.label,
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: IndexedStack(
                    index: _selectedIndex,
                    children: _pages,
                  ),
                ),
              ],
            ),
          );
        }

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
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: _destinations,
          ),
        );
      },
    );
  }
}
