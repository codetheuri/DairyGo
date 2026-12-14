import '../../../collection/data/models/milk_collection_model.dart';
import '../datasources/settings_remote_data_source.dart';
import '../models/settings_models.dart';
import '../../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final SettingsRemoteDataSource _remoteDataSource;

  SettingsRepositoryImpl(this._remoteDataSource);

  @override
  Future<SaccoProfileModel> getSaccoProfile() {
    return _remoteDataSource.getSaccoProfile();
  }

  @override
  Future<List<MilkPriceModel>> getPriceHistory() {
    return _remoteDataSource.getPriceHistory();
  }

  @override
  Future<SaccoPriceCheck> setMilkPrice(
    SetPriceRequestModel request, {
    String? reason,
    bool preview = false,
  }) {
    return _remoteDataSource.setMilkPrice(
      request,
      reason: reason,
      preview: preview,
    );
  }

  @override
  Future<SaccoSettingsModel> getSettings() => _remoteDataSource.getSettings();

  @override
  Future<SaccoSettingsModel> updateTolerance(double litres) =>
      _remoteDataSource.updateTolerance(litres);

  @override
  Future<SaccoSettingsModel> updateInactiveAfterDays(int days) =>
      _remoteDataSource.updateInactiveAfterDays(days);

  @override
  Future<SaccoSettingsModel> updateRecordingSms(String phones, int hour) =>
      _remoteDataSource.updateRecordingSms(phones, hour);

  @override
  Future<SaccoSettingsModel> updateAdvanceRules({
    required double limit,
    required int fromDay,
    required int milkPercent,
  }) => _remoteDataSource.updateAdvanceRules(
    limit: limit,
    fromDay: fromDay,
    milkPercent: milkPercent,
  );
}
