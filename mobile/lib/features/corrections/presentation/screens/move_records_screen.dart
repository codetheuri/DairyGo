import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/layout/breakpoints.dart';
import '../../../../core/network/api_call.dart';
import '../../../collection/presentation/controllers/collection_controller.dart';
import '../../../field_operations/presentation/controllers/field_ops_controller.dart';
import '../../data/corrections_models.dart';
import '../corrections_providers.dart';

/// Records saved on the wrong collector's account (a collector used a
/// colleague's phone): choose the account and the day, tick the records,
/// and move them to the collector who made them, with a reason. Only who
/// made them changes; litres, prices and the farmers' pay stay.
class MoveRecordsScreen extends ConsumerStatefulWidget {
  const MoveRecordsScreen({super.key});

  @override
  ConsumerState<MoveRecordsScreen> createState() => _MoveRecordsScreenState();
}

class _MoveRecordsScreenState extends ConsumerState<MoveRecordsScreen> {
  int? _from;
  int? _to;
  late DateTime _day;
  List<DayRecord>? _records;
  final _chosen = <String>{};
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  static final _dayFmt = DateFormat('EEE d MMM y');
  static final _timeFmt = DateFormat('HH:mm');

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _say(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _load() async {
    final from = _from;
    if (from == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _records = null;
      _chosen.clear();
    });
    try {
      final list = await ref
          .read(correctionsServiceProvider)
          .collectorDay(from, _day);
      if (mounted) setState(() => _records = list);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDay(DateTime earliest) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: earliest,
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null) {
      setState(() => _day = picked);
      _load();
    }
  }

  Future<void> _move(List<Collector> collectors) async {
    final records = [
      for (final r in _records ?? const <DayRecord>[])
        if (_chosen.contains(r.id)) r,
    ];
    final to = _to;
    if (records.isEmpty) return _say('Tick the records to move');
    if (to == null) return _say('Choose who really made them');
    if (_reason.text.trim().length < 3) {
      return _say('Say why they are being moved');
    }
    String name(int? id) => collectors
        .firstWhere(
          (c) => c.id == id,
          orElse: () => const Collector(id: 0, name: '?'),
        )
        .name;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Move ${records.length} to ${name(to)}?'),
        content: Text(
          'They were saved on ${name(_from)}\'s account. Only who made them changes: '
          'litres, prices and the farmers\' pay stay the same. Each record keeps a history line.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Move'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final n = await ref
          .read(correctionsServiceProvider)
          .move(
            from: _from!,
            to: to,
            records: records,
            reason: _reason.text.trim(),
          );
      // Each collector's lists and balances follow the move.
      ref.invalidate(milkCollectionsListProvider);
      ref.invalidate(salesListProvider);
      ref.invalidate(spoilageListProvider);
      ref.invalidate(reconciliationProvider(null));
      ref.invalidate(recordingTodayProvider);
      _say('Moved $n to ${name(to)}');
      _reason.clear();
      await _load();
    } catch (e) {
      _say(errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final collectors = ref.watch(lateCollectorsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Move records',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ReadableWidth(
        child: collectors.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(errorText(e), textAlign: TextAlign.center),
            ),
          ),
          data: (c) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              const Text(
                'When a collector records on a colleague\'s phone, the records are saved '
                'as the colleague\'s. Choose the account and the day, tick what the other '
                'collector really did, and move it to them.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _from,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Saved on whose account?',
                ),
                items: [
                  for (final x in c.list)
                    DropdownMenuItem(
                      value: x.id,
                      child: Text(x.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) {
                  setState(() {
                    _from = v;
                    if (_to == v) _to = null;
                  });
                  _load();
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.event_rounded,
                  color: AppColors.primary,
                ),
                title: Text(_dayFmt.format(_day)),
                subtitle: Text('Up to ${c.daysBack} days back'),
                trailing: TextButton(
                  onPressed: () => _pickDay(c.earliestDay),
                  child: const Text('Change'),
                ),
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
              if (_from == null)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Choose the account to see what it saved.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              if (_records != null && _records!.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Nothing was saved on this account that day.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              for (final r in _records ?? const <DayRecord>[])
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _chosen.contains(r.id),
                  onChanged: r.voided
                      ? null
                      : (v) => setState(() {
                          if (v == true) {
                            _chosen.add(r.id);
                          } else {
                            _chosen.remove(r.id);
                          }
                        }),
                  title: Text(
                    [
                      r.kindLabel,
                      if (r.litres > 0) '${_n(r.litres)} L',
                      if (r.party.isNotEmpty) r.party,
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    [
                      if (r.at != null) 'Saved ${_timeFmt.format(r.at!)}',
                      if ((r.shift ?? '').isNotEmpty) r.shift!.toLowerCase(),
                      if (r.voided) 'voided',
                    ].join(' · '),
                  ),
                ),
              if ((_records ?? const []).isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _to,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Who really made them?',
                  ),
                  items: [
                    for (final x in c.list)
                      if (x.id != _from)
                        DropdownMenuItem(
                          value: x.id,
                          child: Text(x.name, overflow: TextOverflow.ellipsis),
                        ),
                  ],
                  onChanged: (v) => setState(() => _to = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reason,
                  decoration: const InputDecoration(
                    labelText: 'Why?',
                    hintText: 'e.g. Recorded on Simon\'s phone',
                  ),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy || _chosen.isEmpty
                      ? null
                      : () => _move(c.list),
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: Text(
                    _chosen.isEmpty
                        ? 'Tick the records to move'
                        : 'Move ${_chosen.length}',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}
