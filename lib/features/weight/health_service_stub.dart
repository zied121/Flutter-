import 'weight_entry.dart';

/// Browser and desktop builds have no Health Connect or HealthKit.
class HealthService {
  static bool get isSupported => false;

  Future<bool> authorize() async => false;

  Future<List<WeightEntry>> importWeights({int days = 90}) async => [];

  Future<int?> stepsToday() async => null;
}
