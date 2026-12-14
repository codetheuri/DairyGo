import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/network/api_call.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/corrections_service.dart';
import '../corrections_providers.dart';

/// What a Sacco administrator fills in to enter a record for an earlier day
/// (from the paper book): the day, whose milk it is, and why. Today, for
/// themselves, it adds nothing to the request.
class EarlierDayController extends ChangeNotifier {
  DateTime? _day; // null: today
  int? _collectorId;
  final reason = TextEditingController();

  DateTime? get day => _day;
  int? get collectorId => _collectorId;
  bool get isEarlier => _day != null;

  /// The day to send, or null for today.
  String? get date => _day == null ? null : CorrectionsService.iso(_day!);

  /// The collector to send, only for an earlier day.
  int? get collectorToSend => isEarlier ? _collectorId : null;

  /// The reason to send, only for an earlier day.
  String? get reasonToSend => isEarlier ? reason.text.trim() : null;

  void setDay(DateTime? d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _day = d == null || !d.isBefore(today) ? null : d;
    notifyListeners();
  }

  void setCollector(int? id) {
    _collectorId = id;
    notifyListeners();
  }

  /// Why the record cannot be sent yet, or null.
  String? problem() {
    if (!isEarlier) return null;
    if (_collectorId == null) return 'Choose the collector the milk belongs to';
    if (reason.text.trim().length < 3) {
      return 'Say why it is entered late (e.g. "From the paper book")';
    }
    return null;
  }

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }
}

/// The "Day" row on a record form for those who may enter earlier days
/// (milk.records.late); nothing for everyone else. Choosing an earlier day
/// asks for the collector and the reason; the record is then marked as
/// entered late by this person.
class EarlierDaySection extends ConsumerWidget {
  final EarlierDayController controller;

  const EarlierDaySection({super.key, required this.controller});

  static final _fmt = DateFormat('EEE d MMM y');

  Future<void> _pickDay(BuildContext context, DateTime earliest) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: controller.day ?? today,
      firstDate: earliest,
      lastDate: today,
      helpText: 'Which day is this record for?',
    );
    if (picked != null) controller.setDay(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final may =
        ref
            .watch(authControllerProvider)
            .valueOrNull
            ?.user
            ?.canEnterEarlierDays ??
        false;
    if (!may) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final collectors = controller.isEarlier
            ? ref.watch(lateCollectorsProvider)
            : null;
        final now = DateTime.now();
        final earliest =
            ref.watch(lateCollectorsProvider).valueOrNull?.earliestDay ??
            DateTime(now.year, now.month, now.day - 31);
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: controller.isEarlier
                ? AppColors.warning.withValues(alpha: 0.08)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: controller.isEarlier
                  ? AppColors.warning
                  : AppColors.cardBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    controller.isEarlier
                        ? Icons.history_rounded
                        : Icons.today_rounded,
                    color: controller.isEarlier
                        ? AppColors.warning
                        : AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      controller.isEarlier
                          ? _fmt.format(controller.day!)
                          : 'Today',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  if (controller.isEarlier)
                    TextButton(
                      onPressed: () => controller.setDay(null),
                      child: const Text('Today'),
                    ),
                  TextButton.icon(
                    onPressed: () => _pickDay(context, earliest),
                    icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                    label: Text(
                      controller.isEarlier ? 'Change' : 'Earlier day',
                    ),
                  ),
                ],
              ),
              if (controller.isEarlier) ...[
                const SizedBox(height: 4),
                const Text(
                  'A missed day, e.g. from the paper book. It is marked as entered '
                  'late by you, with the reason, and the farmer still gets the SMS.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                collectors!.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text(
                    errorText(e),
                    style: const TextStyle(color: AppColors.error),
                  ),
                  data: (c) => DropdownButtonFormField<int>(
                    initialValue:
                        c.list.any((x) => x.id == controller.collectorId)
                        ? controller.collectorId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Whose milk is it? (the collector)',
                    ),
                    items: [
                      for (final x in c.list)
                        DropdownMenuItem(
                          value: x.id,
                          child: Text(x.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: controller.setCollector,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller.reason,
                  decoration: const InputDecoration(
                    labelText: 'Why is it entered late?',
                    hintText: 'e.g. From the paper book',
                  ),
                  textCapitalization: TextCapitalization.sentences,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
