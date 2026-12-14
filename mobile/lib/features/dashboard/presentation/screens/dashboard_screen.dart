import '../../../corrections/presentation/corrections_providers.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/fitted_tab.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/cache/keep_fresh.dart';
import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../finance/presentation/screens/money_home_screen.dart';
import '../controllers/dashboard_controller.dart';
import '../widgets/collector_dashboard_view.dart';
import '../widgets/executive_dashboard_view.dart';
import '../../../../core/widgets/skeleton.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with SingleTickerProviderStateMixin {
  TabController? _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this, initialIndex: 1);
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.valueOrNull?.user;
    // The accountant's home is the Sacco's money, not milk.
    if (user?.usesBooksLayout ?? false) return const MoneyHomeScreen();
    final isExecutive = user?.seesExecutiveDashboard ?? false;

    final collectorAsync = ref.watch(collectorDashboardProvider(null));
    // Only executives may read the Sacco-wide summary; collectors would get 403.
    final executiveAsync = isExecutive
        ? ref.watch(executiveDashboardProvider(7))
        : null;

    // The two-line title and the tab bar grow with the user's text size.
    final textScaler = MediaQuery.textScalerOf(context);

    return RefreshOnShow(
      providers: [
        // Board members may not see it; its "no access" is not re-asked.
        if (!isExecutive || collectorAsync.hasValue)
          collectorDashboardProvider(null),
        if (isExecutive) executiveDashboardProvider(7),
        if (isExecutive) recordingTodayProvider,
      ],
      // Left open during collection, it keeps up with other phones.
      every: const Duration(minutes: 1),
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: textScaler.scale(kToolbarHeight),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user?.fullName ?? 'Dairy Sacco',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                user?.displayRole ?? 'Field Milk Collector',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Sacco Settings & Pricing',
              icon: const Icon(
                Icons.settings_outlined,
                color: AppColors.primary,
              ),
              onPressed: () => context.push(AppRoutes.settings),
            ),
          ],
          bottom: isExecutive
              ? PreferredSize(
                  preferredSize: Size.fromHeight(textScaler.scale(64)),
                  child: Container(
                    color: Colors.white,
                    child: TabBar(
                      controller: _tabController,
                      indicatorColor: AppColors.primary,
                      labelColor: AppColors.primary,
                      unselectedLabelColor: AppColors.textSecondary,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      tabs: const [
                        FittedTab(
                          icon: Icons.badge_outlined,
                          label: 'Collector Shift',
                        ),
                        FittedTab(
                          icon: Icons.insights_rounded,
                          label: 'Overview',
                        ),
                      ],
                    ),
                  ),
                )
              : null,
        ),
        body: isExecutive
            ? TabBarView(
                controller: _tabController,
                children: [
                  // Collector Dashboard View with graceful permission handling
                  collectorAsync.when(
                    data: (data) => CollectorDashboardView(
                      data: data,
                      onRefresh: () => ref.refreshFromServer([
                        collectorDashboardProvider(null).future,
                      ]),
                    ),
                    loading: () => const DashboardSkeleton(),
                    error: (err, stack) {
                      final msg = err.toString().replaceAll('Exception: ', '');
                      if (msg.toLowerCase().contains('forbidden') ||
                          msg.toLowerCase().contains('permissions')) {
                        return SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(height: 40),
                              Icon(
                                Icons.insights_rounded,
                                size: 54,
                                color: AppColors.primary.withValues(alpha: 0.5),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Field Collector Shift Data',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'You are logged in as a Sacco Executive / Board Member. Switch to Executive Overview tab for Sacco-wide analytics.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        );
                      }
                      return ErrorView(
                        message: msg,
                        onRetry: () => ref.refresh(
                          collectorDashboardProvider(null).future,
                        ),
                      );
                    },
                  ),

                  // Executive Summary Dashboard View
                  executiveAsync!.when(
                    data: (data) => ExecutiveDashboardView(
                      data: data,
                      onRefresh: () => ref.refreshFromServer([
                        executiveDashboardProvider(7).future,
                        recordingTodayProvider.future,
                      ]),
                    ),
                    loading: () => const DashboardSkeleton(),
                    error: (err, stack) => ErrorView(
                      message: err.toString().replaceAll('Exception: ', ''),
                      onRetry: () =>
                          ref.refresh(executiveDashboardProvider(7).future),
                    ),
                  ),
                ],
              )
            : collectorAsync.when(
                data: (data) => CollectorDashboardView(
                  data: data,
                  onRefresh: () => ref.refreshFromServer([
                    collectorDashboardProvider(null).future,
                  ]),
                ),
                loading: () => const DashboardSkeleton(),
                error: (err, stack) => ErrorView(
                  message: err.toString().replaceAll('Exception: ', ''),
                  onRetry: () =>
                      ref.refresh(collectorDashboardProvider(null).future),
                ),
              ),
      ),
    );
  }
}
