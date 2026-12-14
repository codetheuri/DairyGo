import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/corrections_models.dart';
import '../corrections_providers.dart';

/// Who has recorded today, on the admin's and the board's Home: each
/// collector, what they have saved so far, and when they last recorded.
/// Milk that is not recorded is milk the Sacco cannot account for, so a
/// collector with nothing shows in red.
class RecordingTodayCard extends ConsumerWidget {
  const RecordingTodayCard({super.key});

  static final _time = DateFormat('HH:mm');
  static final _day = DateFormat('d MMM');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(recordingTodayProvider);
    final user = ref.watch(authControllerProvider).valueOrNull?.user;
    final d = day.valueOrNull;
    if (d == null || d.collectors.isEmpty) {
      // Loading, failed or no collectors: the rest of Home still shows.
      return const SizedBox.shrink();
    }
    final total = d.collectors.length;
    final all = d.recorded == total;
    final none = d.recorded == 0;
    final color = all
        ? AppColors.success
        : none
        ? AppColors.error
        : AppColors.warning;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                all ? Icons.task_alt_rounded : Icons.edit_note_rounded,
                color: color,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Recording today',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              Text(
                '${d.recorded} of $total',
                style: TextStyle(fontWeight: FontWeight.bold, color: color),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            none
                ? 'No collector has recorded milk today.'
                : '${_n(d.litres)} L from ${d.farmers} farmers'
                      '${d.recentFarmers > d.farmers ? ' (${d.recentFarmers} brought milk in the last 30 days)' : ''}.',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          for (final c in d.collectors) _row(c),
          if (user?.seesAllRecords ?? false)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.push('/corrections/late'),
                icon: const Icon(Icons.history_rounded, size: 18),
                label: const Text('Entered late'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(CollectorRecording c) {
    final what = c.recorded
        ? [
            if (c.intakes > 0)
              '${c.intakes} ${c.intakes == 1 ? 'intake' : 'intakes'}, ${_n(c.litres)} L',
            if (c.sales > 0) '${c.sales} ${c.sales == 1 ? 'sale' : 'sales'}',
            if (c.lastSavedAt != null)
              'last at ${_time.format(c.lastSavedAt!)}',
          ].join(' · ')
        : c.lastDay == null
        ? 'Nothing yet · has never recorded'
        : 'Nothing yet · last recorded ${_day.format(c.lastDay!)}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Icon(
              Icons.circle,
              size: 10,
              color: c.recorded ? AppColors.success : AppColors.error,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  what,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.recorded
                        ? AppColors.textSecondary
                        : AppColors.error,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}
