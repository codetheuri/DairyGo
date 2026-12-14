/// Correcting earlier days, and who has recorded: plain models read from the
/// API (no code generation).
library;

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;
int _int(Object? v) => (v as num?)?.toInt() ?? 0;
DateTime? _time(Object? v) =>
    v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;
DateTime _day(Object? v) => v is String
    ? (DateTime.tryParse(v.substring(0, 10)) ?? DateTime(2000))
    : DateTime(2000);

/// Someone who records milk: who a record entered late or moved can belong to.
class Collector {
  final int id;
  final String name;

  const Collector({required this.id, required this.name});

  factory Collector.fromJson(Map<String, dynamic> j) =>
      Collector(id: _int(j['id']), name: (j['name'] as String?) ?? '');
}

/// The collectors, and how far back the caller may go.
class Collectors {
  final List<Collector> list;
  final DateTime earliestDay;
  final int daysBack;

  const Collectors({
    required this.list,
    required this.earliestDay,
    required this.daysBack,
  });

  factory Collectors.fromJson(Map<String, dynamic> j) {
    final now = DateTime.now();
    final back = _int(j['days_back']) == 0 ? 31 : _int(j['days_back']);
    final earliest = (j['earliest_day'] as String?) ?? '';
    return Collectors(
      list: [
        for (final c in (j['collectors'] as List?) ?? const [])
          Collector.fromJson(c as Map<String, dynamic>),
      ],
      earliestDay: earliest.isEmpty
          ? DateTime(now.year, now.month, now.day - back)
          : _day(earliest),
      daysBack: back,
    );
  }
}

/// One record an account saved on a day, to choose which to move.
class DayRecord {
  final String kind; // INTAKE, SALE, SPOILAGE, PAYMENT
  final String id;
  final DateTime? at;
  final String? shift;
  final double litres;
  final double amount;
  final String party;
  final bool voided;

  const DayRecord({
    required this.kind,
    required this.id,
    this.at,
    this.shift,
    required this.litres,
    required this.amount,
    required this.party,
    required this.voided,
  });

  factory DayRecord.fromJson(Map<String, dynamic> j) => DayRecord(
    kind: (j['kind'] as String?) ?? '',
    id: (j['id'] as String?) ?? '',
    at: _time(j['at']),
    shift: j['shift'] as String?,
    litres: _num(j['litres']),
    amount: _num(j['amount']),
    party: (j['party'] as String?) ?? '',
    voided: j['voided'] == true,
  );

  String get kindLabel => switch (kind) {
    'INTAKE' => 'Intake',
    'SALE' => 'Sale',
    'SPOILAGE' => 'Spoilage',
    'PAYMENT' => 'Customer payment',
    _ => kind,
  };
}

/// A record entered late or for another collector.
class LateRecord {
  final String kind; // INTAKE, SALE, SPOILAGE, TRANSFER, PAYMENT
  final String id;
  final DateTime day;
  final double litres;
  final double amount;
  final int collectorId;
  final String collectorName;
  final String party;
  final String reason;
  final String enteredBy;
  final DateTime? enteredAt;

  const LateRecord({
    required this.kind,
    required this.id,
    required this.day,
    required this.litres,
    required this.amount,
    required this.collectorId,
    required this.collectorName,
    required this.party,
    required this.reason,
    required this.enteredBy,
    this.enteredAt,
  });

  factory LateRecord.fromJson(Map<String, dynamic> j) => LateRecord(
    kind: (j['kind'] as String?) ?? '',
    id: (j['id'] as String?) ?? '',
    day: _day(j['day']),
    litres: _num(j['litres']),
    amount: _num(j['amount']),
    collectorId: _int(j['collector_id']),
    collectorName: (j['collector_name'] as String?) ?? '',
    party: (j['party'] as String?) ?? '',
    reason: (j['late_reason'] as String?) ?? '',
    enteredBy: (j['entered_by'] as String?) ?? '',
    enteredAt: _time(j['entered_at']),
  );

  String get kindLabel => switch (kind) {
    'INTAKE' => 'Intake',
    'SALE' => 'Sale',
    'SPOILAGE' => 'Spoilage',
    'TRANSFER' => 'Transfer',
    'PAYMENT' => 'Customer payment',
    _ => kind,
  };
}

/// What one collector saved for a day.
class CollectorRecording {
  final int id;
  final String name;
  final int intakes;
  final double litres;
  final int farmers;
  final int sales;
  final double soldLitres;
  final DateTime? lastSavedAt;
  final DateTime? lastDay;
  final bool recorded;

  const CollectorRecording({
    required this.id,
    required this.name,
    required this.intakes,
    required this.litres,
    required this.farmers,
    required this.sales,
    required this.soldLitres,
    this.lastSavedAt,
    this.lastDay,
    required this.recorded,
  });

  factory CollectorRecording.fromJson(Map<String, dynamic> j) =>
      CollectorRecording(
        id: _int(j['id']),
        name: (j['name'] as String?) ?? '',
        intakes: _int(j['intakes']),
        litres: _num(j['litres']),
        farmers: _int(j['farmers']),
        sales: _int(j['sales']),
        soldLitres: _num(j['sold_litres']),
        lastSavedAt: _time(j['last_saved_at']),
        lastDay: j['last_day'] is String ? _day(j['last_day']) : null,
        recorded: j['recorded'] == true,
      );
}

/// Who recorded on a day.
class RecordingDay {
  final DateTime date;
  final List<CollectorRecording> collectors;
  final int recorded;
  final double litres;
  final int farmers;
  final int recentFarmers;

  const RecordingDay({
    required this.date,
    required this.collectors,
    required this.recorded,
    required this.litres,
    required this.farmers,
    required this.recentFarmers,
  });

  factory RecordingDay.fromJson(Map<String, dynamic> j) => RecordingDay(
    date: _day(j['date']),
    collectors: [
      for (final c in (j['collectors'] as List?) ?? const [])
        CollectorRecording.fromJson(c as Map<String, dynamic>),
    ],
    recorded: _int(j['recorded']),
    litres: _num(j['litres']),
    farmers: _int(j['farmers']),
    recentFarmers: _int(j['recent_farmers']),
  );
}
