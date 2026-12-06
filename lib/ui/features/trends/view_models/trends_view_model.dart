import 'package:flutter/foundation.dart';

import '../../../../data/repositories/period_repository.dart';
import '../../../../data/repositories/tracking_repository.dart';
import '../../../../domain/models/trends_models.dart';
import '../../../../domain/utils/trends_calculator.dart';
import '../../app_state/app_view_model.dart';

class TrendsViewModel extends ChangeNotifier {
  TrendsViewModel({
    required this._trackingRepository,
    required this._periodRepository,
    required this._appViewModel,
  }) {
    final now = DateTime.now();
    _calendarMonth = DateTime(now.year, now.month, 1);
  }

  final TrackingRepository _trackingRepository;
  final PeriodRepository _periodRepository;
  final AppViewModel _appViewModel;

  TrendsRange _range = TrendsRange.days7;
  TrendsRange get range => _range;

  TrendsViewMode _viewMode = TrendsViewMode.baby;
  TrendsViewMode get viewMode =>
      _appViewModel.settings.trackPeriods ? _viewMode : TrendsViewMode.baby;

  GrowthMetric _growthMetric = GrowthMetric.weight;
  GrowthMetric get growthMetric => _growthMetric;

  late DateTime _calendarMonth;
  DateTime get calendarMonth => _calendarMonth;

  BabyTrendsSnapshot? _babySnapshot;
  BabyTrendsSnapshot? get babySnapshot => _babySnapshot;

  MotherTrendsSnapshot? _motherSnapshot;
  MotherTrendsSnapshot? get motherSnapshot => _motherSnapshot;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Future<void> refresh() async {
    _isLoading = true;
    notifyListeners();
    try {
      final settings = _appViewModel.settings;
      final nowLocal = DateTime.now();
      final data = await _trackingRepository.getRangeData(days: _range.days);

      _babySnapshot = TrendsCalculator.computeBabyTrends(
        range: _range,
        nowLocal: nowLocal,
        nightStart: settings.nightStart,
        nightEnd: settings.nightEnd,
        babyBirthDate: settings.profile?.birthDate,
        feeds: data.feeds,
        sleeps: data.sleeps,
        diapers: data.diapers,
        bottles: data.bottles,
        pumps: data.pumps,
        solids: data.solids,
        growthRecords: data.growth,
      );

      final periods = await _periodRepository.listPeriods();
      final cycle = TrendsCalculator.computeCycleSummary(periods, nowLocal);
      _motherSnapshot = MotherTrendsSnapshot(
        cycleSummary: cycle,
        dailySupply: _babySnapshot!.dailyFeeding,
        periodDateStrings: TrendsCalculator.expandPeriodDates(
          periods,
          nowLocal,
        ),
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setRange(TrendsRange range) async {
    if (_range == range) return;
    _range = range;
    await refresh();
  }

  void setViewMode(TrendsViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    notifyListeners();
  }

  void setGrowthMetric(GrowthMetric metric) {
    if (_growthMetric == metric) return;
    _growthMetric = metric;
    notifyListeners();
  }

  void changeCalendarMonth(int deltaMonths) {
    _calendarMonth = DateTime(
      _calendarMonth.year,
      _calendarMonth.month + deltaMonths,
      1,
    );
    notifyListeners();
  }

  Future<void> startPeriodToday() async {
    await _periodRepository.startPeriodToday();
    await refresh();
  }

  Future<void> endPeriodToday() async {
    await _periodRepository.endPeriodToday();
    await refresh();
  }

  Future<void> saveManualOrEditPeriod({
    int? id,
    required String startDate,
    String endDate = '',
    String notes = '',
  }) async {
    await _periodRepository.saveManualOrEditPeriod(
      id: id,
      startDate: startDate,
      endDate: endDate,
      notes: notes,
    );
    await refresh();
  }

  Future<void> softDeletePeriod(int id) async {
    await _periodRepository.softDeletePeriod(id);
    await refresh();
  }

  Future<void> restorePeriod(int id) async {
    await _periodRepository.restorePeriod(id);
    await refresh();
  }
}
