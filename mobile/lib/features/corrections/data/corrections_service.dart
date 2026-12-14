import 'package:dio/dio.dart';

import '../../../core/network/api_call.dart';
import 'corrections_models.dart';

/// Correcting earlier days (Sacco administrators) and who has recorded.
/// A missed intake, sale or spoilage itself goes through the ordinary record
/// endpoints with a day, collector_id and late_reason.
class CorrectionsService {
  final Dio _dio;

  CorrectionsService(this._dio);

  static const _base = '/api/v1/sacco';

  static String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// The collectors a record can belong to, and how far back is allowed.
  Future<Collectors> collectors() async {
    final data = await apiData(
      () => _dio.get('$_base/collectors'),
      'Could not load the collectors',
    );
    return Collectors.fromJson(data);
  }

  /// What one account saved on a day.
  Future<List<DayRecord>> collectorDay(int collectorId, DateTime day) async {
    final data = await apiData(
      () => _dio.get(
        '$_base/collector-records',
        queryParameters: {'collector_id': collectorId, 'date': iso(day)},
      ),
      'Could not load the records',
    );
    return [
      for (final r in (data['records'] as List?) ?? const [])
        DayRecord.fromJson(r as Map<String, dynamic>),
    ];
  }

  /// Moves records to the collector who made them; returns how many moved.
  Future<int> move({
    required int from,
    required int to,
    required List<DayRecord> records,
    required String reason,
  }) async {
    final data = await apiData(
      () => _dio.post(
        '$_base/collector-records/move',
        data: {
          'from_collector_id': from,
          'to_collector_id': to,
          'records': [
            for (final r in records) {'kind': r.kind, 'id': r.id},
          ],
          'reason': reason,
        },
      ),
      'Could not move the records',
    );
    return (data['moved'] as num?)?.toInt() ?? 0;
  }

  /// Records entered late or for another collector, for days from..to.
  Future<List<LateRecord>> lateRecords(DateTime from, DateTime to) async {
    final data = await apiData(
      () => _dio.get(
        '$_base/late-entries',
        queryParameters: {'from': iso(from), 'to': iso(to)},
      ),
      'Could not load the records entered late',
    );
    return [
      for (final r in (data['records'] as List?) ?? const [])
        LateRecord.fromJson(r as Map<String, dynamic>),
    ];
  }

  /// Who recorded on a day (today when null).
  Future<RecordingDay> recording([DateTime? day]) async {
    final data = await apiData(
      () => _dio.get(
        '$_base/dashboard/recording',
        queryParameters: {if (day != null) 'date': iso(day)},
      ),
      'Could not load who has recorded',
    );
    return RecordingDay.fromJson(data);
  }
}
