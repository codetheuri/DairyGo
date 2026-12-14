import '../../../collection/data/models/milk_collection_model.dart';
import '../../data/models/settings_models.dart';

abstract class SettingsRepository {
  Future<SaccoProfileModel> getSaccoProfile();
  Future<List<MilkPriceModel>> getPriceHistory();
  Future<SaccoPriceCheck> setMilkPrice(
    SetPriceRequestModel request, {
    String? reason,
    bool preview = false,
  });
  Future<SaccoSettingsModel> getSettings();
  Future<SaccoSettingsModel> updateTolerance(double litres);

  /// Days without milk after which active farmers become inactive; 0 = never.
  Future<SaccoSettingsModel> updateInactiveAfterDays(int days);

  /// Who gets the daily "who has recorded" SMS (comma-separated; empty
  /// stops it) and the hour it goes.
  Future<SaccoSettingsModel> updateRecordingSms(String phones, int hour);

  /// 0 removes the limit.
  Future<SaccoSettingsModel> updateAdvanceRules({
    required double limit,
    required int fromDay,
    required int milkPercent,
  });
}
