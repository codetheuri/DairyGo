import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../data/corrections_models.dart';
import '../data/corrections_service.dart';

final correctionsServiceProvider = Provider<CorrectionsService>(
  (ref) => CorrectionsService(ref.watch(dioClientProvider)),
);

/// The collectors a late record can belong to (admins who may enter
/// earlier days).
final lateCollectorsProvider = FutureProvider.autoDispose<Collectors>(
  (ref) => ref.watch(correctionsServiceProvider).collectors(),
);

/// Records entered late, for the month starting on the given first day.
final lateRecordsProvider = FutureProvider.autoDispose
    .family<List<LateRecord>, DateTime>((ref, month) {
      final last = DateTime(month.year, month.month + 1, 0);
      return ref.watch(correctionsServiceProvider).lateRecords(month, last);
    });

/// Who has recorded today.
final recordingTodayProvider = FutureProvider.autoDispose<RecordingDay>(
  (ref) => ref.watch(correctionsServiceProvider).recording(),
);
