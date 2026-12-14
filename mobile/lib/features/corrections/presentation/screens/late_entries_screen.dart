import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/layout/breakpoints.dart';
import '../../../../core/network/api_call.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/corrections_models.dart';
import '../corrections_providers.dart';

/// Records entered late, or for another collector, in a month: how many per
/// collector, and each one with who entered it and why. A collector whose
/// days are mostly typed in later is a collector who is not recording.
class LateEntriesScreen extends ConsumerStatefulWidget {
  const LateEntriesScreen({super.key});

  @override
  ConsumerState<LateEntriesScreen> createState() => _LateEntriesScreenState();
}

class _LateEntriesScreenState extends ConsumerState<LateEntriesScreen> {
  late DateTime _month;
  static final _monthFmt = DateFormat('MMMM y');
  static final _dayFmt = DateFormat('EEE d MMM');

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  void _shift(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).valueOrNull?.user;
    final now = DateTime.now();
    final isThisMonth = _month.year == now.year && _month.month == now.month;
    final list = ref.watch(lateRecordsProvider(_month));
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Entered late',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ReadableWidth(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Month before',
                    onPressed: () => _shift(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      _monthFmt.format(_month),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Month after',
                    onPressed: isThisMonth ? null : () => _shift(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(lateRecordsProvider(_month).future),
                child: list.when(
                  loading: () => const ListSkeleton(rows: 6),
                  error: (e, _) => ErrorView(
                    message: errorText(e),
                    onRetry: () => ref.invalidate(lateRecordsProvider(_month)),
                  ),
                  data: (rows) =>
                      _list(rows, canMove: user?.canMoveRecords ?? false),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(List<LateRecord> rows, {required bool canMove}) {
    // How many each collector's account had entered for them.
    final byCollector = <String, int>{};
    for (final r in rows) {
      final who = r.collectorName.isEmpty ? 'Unknown' : r.collectorName;
      byCollector[who] = (byCollector[who] ?? 0) + 1;
    }
    final counts = byCollector.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        const Text(
          'Records someone else entered for a collector: a missed day from the paper '
          'book, or a day they could not record. Collectors should record as the '
          'milk comes in; many here means someone is not.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        // Records saved on the wrong collector's account (a colleague's
        // phone) are moved, not entered again.
        if (canMove)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => context.push('/corrections/move'),
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text('Move records'),
            ),
          ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Nothing was entered late this month.',
              textAlign: TextAlign.center,
            ),
          ),
        if (counts.isNotEmpty) ...[
          const Text(
            'For each collector',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          for (final c in counts)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.person_outline_rounded,
                color: AppColors.primary,
              ),
              title: Text(c.key),
              trailing: Text(
                '${c.value} ${c.value == 1 ? 'record' : 'records'}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          const Divider(height: 24),
          const Text(
            'Each record',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ],
        for (final r in rows)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(_icon(r.kind), color: AppColors.warning),
            title: Text(
              [
                r.kindLabel,
                _dayFmt.format(r.day),
                if (r.litres > 0) '${_n(r.litres)} L',
                if (r.party.isNotEmpty) r.party,
              ].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              'For ${r.collectorName.isEmpty ? 'a collector' : r.collectorName}'
              '${r.enteredBy.isEmpty ? '' : ', entered by ${r.enteredBy}'}'
              '${r.enteredAt == null ? '' : ' on ${_dayFmt.format(r.enteredAt!)}'}'
              ': ${r.reason}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  static IconData _icon(String kind) => switch (kind) {
    'INTAKE' => Icons.water_drop_outlined,
    'SALE' => Icons.storefront_outlined,
    'SPOILAGE' => Icons.warning_amber_rounded,
    'TRANSFER' => Icons.swap_horiz_rounded,
    _ => Icons.payments_outlined,
  };
}
