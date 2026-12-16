import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../state/farm_cubit.dart';
import '../screens/bills/bills_screen.dart';
import '../screens/customers/customers_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/milk/milk_entry_screen.dart';
import '../screens/more/more_screen.dart';

/// Tab indexes of the main navigation.
class AppTab {
  AppTab._();
  static const home = 0;
  static const milk = 1;
  static const customers = 2;
  static const bills = 3;
  static const more = 4;
}

/// Main navigation: bottom bar on phones, side bar on tablets/desktop.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  /// Switches to another main tab from anywhere inside the shell.
  static void goTo(BuildContext context, int tab) {
    context.findAncestorStateOfType<_AppShellState>()?._select(tab);
  }

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = AppTab.home;
  final _visited = <int>{AppTab.home};

  void _select(int i) {
    if (!mounted) return;
    // Close any pushed screens so the tab is visible.
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() {
      _index = i;
      _visited.add(i);
    });
  }

  Widget _tab(int i) {
    switch (i) {
      case AppTab.home:
        return const HomeScreen();
      case AppTab.milk:
        return const MilkEntryScreen();
      case AppTab.customers:
        return const CustomersScreen();
      case AppTab.bills:
        return const BillsScreen();
      default:
        return const MoreScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final items = [
      (Icons.home_outlined, Icons.home_rounded, l.t('nav_home')),
      (Icons.water_drop_outlined, Icons.water_drop_rounded, l.t('nav_milk')),
      (
        Icons.people_outline_rounded,
        Icons.people_rounded,
        l.t('nav_customers'),
      ),
      (
        Icons.receipt_long_outlined,
        Icons.receipt_long_rounded,
        l.t('nav_bills'),
      ),
      (Icons.menu_rounded, Icons.menu_open_rounded, l.t('nav_more')),
    ];

    // Lazily build tabs the first time they are opened, then keep them.
    final body = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < items.length; i++)
          _visited.contains(i) ? _tab(i) : const SizedBox.shrink(),
      ],
    );

    final content = Column(
      children: [
        const _PendingSyncBanner(),
        Expanded(child: body),
      ],
    );

    final width = MediaQuery.sizeOf(context).width;
    if (width >= 840) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                extended: width >= 1100,
                minExtendedWidth: 220,
                selectedIndex: _index,
                onDestinationSelected: _select,
                labelType: width >= 1100
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: _Brand(extended: width >= 1100),
                ),
                destinations: [
                  for (final it in items)
                    NavigationRailDestination(
                      icon: Icon(it.$1),
                      selectedIcon: Icon(it.$2),
                      label: Text(it.$3),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: content),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: content,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (final it in items)
            NavigationDestination(
              icon: Icon(it.$1),
              selectedIcon: Icon(it.$2),
              label: it.$3,
              tooltip: it.$3,
            ),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) {
    const logo = BrandMark(size: 44);
    if (!extended) return logo;
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        logo,
        SizedBox(width: 10),
        Text(
          'RS Milk Mojo',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
      ],
    );
  }
}

/// The RS Milk Mojo logo mark.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33F4AD78),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.water_drop_rounded,
            color: Colors.white.withValues(alpha: 0.55),
            size: size * 0.78,
          ),
          Text(
            'RS',
            style: TextStyle(
              fontFamily: 'Poppins',
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: size * 0.32,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingSyncBanner extends StatelessWidget {
  const _PendingSyncBanner();

  @override
  Widget build(BuildContext context) {
    final pending = context.read<FarmCubit>().pendingSync;
    return ValueListenableBuilder<bool>(
      valueListenable: pending,
      builder: (context, value, _) {
        if (!value) return const SizedBox.shrink();
        return Material(
          color: AppColors.warningBg,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.cloud_upload_outlined,
                    color: AppColors.warningText,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr('pending_sync_banner'),
                      style: const TextStyle(
                        color: AppColors.warningText,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
