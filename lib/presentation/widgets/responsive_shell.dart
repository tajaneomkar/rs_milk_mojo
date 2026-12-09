import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../domain/models/farm.dart';
import '../../../state/app_cubit.dart';
import '../screens/billing/billing_screen.dart';
import '../screens/customers/customers_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/milk/milk_screen.dart';
import '../screens/more/more_screen.dart';

class ResponsiveShell extends StatefulWidget {
  const ResponsiveShell({super.key});

  @override
  State<ResponsiveShell> createState() => _ResponsiveShellState();
}

class _ResponsiveShellState extends State<ResponsiveShell> {
  int _index = 0;
  int _milkInitialTab = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 720;
    final extendedRail = width >= 1120;

    return BlocConsumer<AppCubit, AppState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: AppColors.overdue,
            ),
          );
          context.read<AppCubit>().clearMessages();
        } else if (state.infoMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.infoMessage!)),
          );
          context.read<AppCubit>().clearMessages();
        }
      },
      builder: (context, state) {
        final farm = state.activeFarm;
        if (farm == null) return const SizedBox.shrink();

        final pages = [
          DashboardScreen(
            onRecordShift: () => setState(() {
              _milkInitialTab = 1;
              _index = 1;
            }),
            onOpenDeliverySheet: () => setState(() {
              _milkInitialTab = 0;
              _index = 1;
            }),
            onOpenBilling: () => setState(() => _index = 3),
          ),
          MilkScreen(
            key: ValueKey('milk_$_milkInitialTab'),
            initialTab: _milkInitialTab,
          ),
          const CustomersScreen(),
          const BillingScreen(),
          const MoreScreen(),
        ];

        final destinations = [
          (Icons.home_outlined, Icons.home, l10n.home),
          (Icons.water_drop_outlined, Icons.water_drop, l10n.milk),
          (Icons.people_outline, Icons.people, l10n.customers),
          (Icons.receipt_long_outlined, Icons.receipt_long, l10n.billing),
          (Icons.more_horiz, Icons.more_horiz, l10n.more),
        ];

        final syncBanner = (!state.syncStatus.isOnline ||
                state.syncStatus.hasPendingOrFailed)
            ? MaterialBanner(
                backgroundColor: state.syncStatus.failedCount > 0
                    ? AppColors.overdueBg
                    : AppColors.pendingSyncBg,
                content: Text(
                  !state.syncStatus.isOnline
                      ? 'Offline mode • ${state.syncStatus.pendingCount} pending sync'
                      : '${state.syncStatus.pendingCount} pending • ${state.syncStatus.failedCount} failed sync',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                actions: [
                  if (state.syncStatus.isOnline &&
                      state.syncStatus.pendingCount > 0)
                    TextButton(
                      onPressed: () => context.read<AppCubit>().syncPending(),
                      child: Text(l10n.t('sync_now')),
                    ),
                  TextButton(
                    onPressed: () => setState(() => _index = 4),
                    child: const Text('Details'),
                  ),
                ],
              )
            : null;

        return Scaffold(
          appBar: AppBar(
            title: state.farms.length > 1
                ? DropdownButtonHideUnderline(
                    child: DropdownButton<Farm>(
                      value: farm,
                      dropdownColor: AppColors.primary,
                      iconEnabledColor: Colors.white,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      items: state.farms
                          .map((f) => DropdownMenuItem(
                                value: f,
                                child: Text(f.name),
                              ))
                          .toList(),
                      onChanged: (f) {
                        if (f != null) context.read<AppCubit>().switchFarm(f);
                      },
                    ),
                  )
                : Text(farm.name),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                  side: BorderSide.none,
                  labelStyle: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  avatar: Icon(
                    state.syncStatus.isOnline
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off,
                    size: 16,
                    color: Colors.white,
                  ),
                  label: Text(
                    state.syncStatus.isOnline
                        ? (state.syncStatus.pendingCount > 0
                            ? '${state.syncStatus.pendingCount} Pending'
                            : l10n.t('synced'))
                        : 'Offline',
                  ),
                  onPressed: () => setState(() => _index = 4),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              if (syncBanner != null) syncBanner,
              Expanded(
                child: Row(
                  children: [
                    if (useRail)
                      NavigationRail(
                        selectedIndex: _index,
                        extended: extendedRail,
                        backgroundColor: AppColors.surface,
                        selectedIconTheme:
                            const IconThemeData(color: AppColors.primary),
                        selectedLabelTextStyle: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                        onDestinationSelected: (i) =>
                            setState(() => _index = i),
                        destinations: [
                          for (final d in destinations)
                            NavigationRailDestination(
                              icon: Icon(d.$1),
                              selectedIcon: Icon(d.$2),
                              label: Text(d.$3),
                            ),
                        ],
                      ),
                    if (useRail) const VerticalDivider(width: 1),
                    Expanded(child: pages[_index]),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: useRail
              ? null
              : NavigationBar(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  destinations: [
                    for (final d in destinations)
                      NavigationDestination(
                        icon: Icon(d.$1),
                        selectedIcon: Icon(d.$2),
                        label: d.$3,
                      ),
                  ],
                ),
        );
      },
    );
  }
}
