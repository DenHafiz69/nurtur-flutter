import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/tracking_repository.dart';
import '../../../../data/services/platform_bridge_service.dart';
import '../../../../domain/models/tracking_events.dart';
import '../../app_state/app_view_model.dart';

/// Manages live Home dashboard status, active timers, Quick Log mutations,
/// and paginated History state.
class TrackingViewModel extends ChangeNotifier {
  TrackingViewModel({
    required this._repository,
    required this._appViewModel,
    PlatformBridgeService? platformBridge,
  })  : _platformBridge = platformBridge ?? PlatformBridgeService(),
        _lastFeedAlertMinutes = _appViewModel.settings.feedAlertMinutes {
    _appViewModel.addListener(_onAppSettingsChanged);
  }

  static const int _pageSize = 25;

  final TrackingRepository _repository;
  final AppViewModel _appViewModel;
  final PlatformBridgeService _platformBridge;
  int _lastFeedAlertMinutes;

  void _onAppSettingsChanged() {
    final nextMinutes = _appViewModel.settings.feedAlertMinutes;
    if (nextMinutes == _lastFeedAlertMinutes) return;
    _lastFeedAlertMinutes = nextMinutes;
    if (_summary.activeFeed != null) {
      unawaited(_syncPlatformHooks());
    }
  }

  HomeStatusSummary _summary = const HomeStatusSummary();
  HomeStatusSummary get summary => _summary;

  List<TimelineEvent> _todayEvents = const [];
  List<TimelineEvent> get todayEvents => _todayEvents;

  List<TimelineEvent> _historyEvents = const [];
  List<TimelineEvent> get historyEvents => _historyEvents;

  EventKind? _historyFilter;
  EventKind? get historyFilter => _historyFilter;

  bool _hasMoreHistory = true;
  bool get hasMoreHistory => _hasMoreHistory;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Timer? _ticker;

  Future<void> refreshAll() async {
    _isLoading = true;
    notifyListeners();
    try {
      final settings = _appViewModel.settings;
      _summary = await _repository.getHomeSummary(
        nightStart: settings.nightStart,
        nightEnd: settings.nightEnd,
      );
      _todayEvents = await _repository.getTodayEvents();
      await _reloadHistory();
      _syncTicker();
      await _syncPlatformHooks();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _syncPlatformHooks() async {
    await _platformBridge.updateWidgetSnapshot(_summary);
    final activeFeed = _summary.activeFeed;
    final activeSleep = _summary.activeSleep;
    if (activeFeed != null && !activeFeed.isPaused) {
      final currentSide = activeFeed.activeSide ?? activeFeed.lastSide;
      final sideLabel = currentSide.label;
      await _platformBridge.updateLiveTimer(
        kind: 'feed',
        title: 'Nursing ($sideLabel)',
        subtitle: 'Active timer in Nurtur',
        startedAtUtc: activeFeed.startedAt,
      );
      final alertMinutes = _appViewModel.settings.feedAlertMinutes;
      final elapsedOnSide = activeFeed.durationForSide(currentSide);
      final remaining = Duration(minutes: alertMinutes) - elapsedOnSide;
      if (alertMinutes > 0 && remaining > Duration.zero) {
        await _platformBridge.scheduleFeedAlert(
          fireAtUtc: DateTime.now().toUtc().add(remaining),
          alertMinutes: alertMinutes,
          sideLabel: sideLabel,
        );
      } else {
        await _platformBridge.cancelFeedAlert();
      }
    } else if (activeSleep != null) {
      await _platformBridge.cancelFeedAlert();
      await _platformBridge.updateLiveTimer(
        kind: 'sleep',
        title: 'Sleeping',
        subtitle: 'Active sleep timer in Nurtur',
        startedAtUtc: activeSleep.startedAt,
      );
    } else {
      await _platformBridge.cancelFeedAlert();
      await _platformBridge.clearLiveTimer();
    }
  }

  void _syncTicker() {
    final needsTicker =
        (_summary.activeFeed != null && !_summary.activeFeed!.isPaused) ||
            _summary.activeSleep != null;
    if (needsTicker && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        notifyListeners();
      });
    } else if (!needsTicker && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> _reloadHistory() async {
    final page = await _repository.getTimelinePage(
      kindFilter: _historyFilter,
      limit: _pageSize,
    );
    _historyEvents = page;
    _hasMoreHistory = page.length >= _pageSize;
  }

  Future<void> setHistoryFilter(EventKind? filter) async {
    _historyFilter = filter;
    await _reloadHistory();
    notifyListeners();
  }

  Future<void> loadMoreHistory() async {
    if (!_hasMoreHistory || _historyEvents.isEmpty) return;
    final cursor = _historyEvents.last.timestamp;
    final more = await _repository.getTimelinePage(
      kindFilter: _historyFilter,
      beforeUtc: cursor,
      limit: _pageSize,
    );
    _historyEvents = [..._historyEvents, ...more];
    _hasMoreHistory = more.length >= _pageSize;
    notifyListeners();
  }

  // --- Nursing Timer Actions ---
  Future<void> startFeed(FeedSide side) async {
    await _repository.startFeed(side);
    await refreshAll();
  }

  Future<void> switchFeedSide() async {
    final active = _summary.activeFeed;
    if (active == null) return;
    final target = (active.activeSide ?? active.lastSide).opposite;
    await _repository.switchFeedSide(target);
    await refreshAll();
  }

  Future<void> togglePauseFeed() async {
    final active = _summary.activeFeed;
    if (active == null) return;
    if (active.isPaused) {
      await _repository.resumeFeed();
    } else {
      await _repository.pauseFeed();
    }
    await refreshAll();
  }

  Future<void> stopFeed() async {
    await _repository.stopFeed();
    await refreshAll();
  }

  Future<void> saveManualOrEditFeed({
    int? id,
    required DateTime startedAt,
    required DateTime endedAt,
    required int leftMinutes,
    required int rightMinutes,
    required FeedSide lastSide,
    String notes = '',
  }) async {
    await _repository.saveManualOrEditFeed(
      id: id,
      startedAt: startedAt,
      endedAt: endedAt,
      leftMinutes: leftMinutes,
      rightMinutes: rightMinutes,
      lastSide: lastSide,
      notes: notes,
    );
    await refreshAll();
  }

  // --- Diaper Actions ---
  Future<DiaperRecord> logDiaper({
    required DiaperKind kind,
    DateTime? loggedAt,
    StoolColor color = StoolColor.none,
    StoolConsistency consistency = StoolConsistency.none,
    String notes = '',
  }) async {
    final record = await _repository.logDiaper(
      kind: kind,
      loggedAt: loggedAt,
      color: color,
      consistency: consistency,
      notes: notes,
    );
    await refreshAll();
    return record;
  }

  Future<void> updateDiaper({
    required int id,
    required DateTime loggedAt,
    required DiaperKind kind,
    StoolColor color = StoolColor.none,
    StoolConsistency consistency = StoolConsistency.none,
    String notes = '',
  }) async {
    await _repository.updateDiaper(
      id: id,
      loggedAt: loggedAt,
      kind: kind,
      color: color,
      consistency: consistency,
      notes: notes,
    );
    await refreshAll();
  }

  // --- Sleep Actions ---
  Future<void> toggleSleep() async {
    if (_summary.activeSleep != null) {
      await _repository.stopSleep();
    } else {
      await _repository.startSleep();
    }
    await refreshAll();
  }

  Future<void> saveManualOrEditSleep({
    int? id,
    required DateTime startedAt,
    required DateTime endedAt,
    String notes = '',
  }) async {
    await _repository.saveManualOrEditSleep(
      id: id,
      startedAt: startedAt,
      endedAt: endedAt,
      notes: notes,
    );
    await refreshAll();
  }

  // --- Bottle, Pump, Solid, Growth Actions ---
  Future<BottleRecord> logBottle({
    required MilkType milkType,
    required int amountMl,
    DateTime? loggedAt,
    String notes = '',
  }) async {
    final rec = await _repository.logBottle(
      milkType: milkType,
      amountMl: amountMl,
      loggedAt: loggedAt,
      notes: notes,
    );
    await refreshAll();
    return rec;
  }

  Future<void> updateBottle({
    required int id,
    required DateTime loggedAt,
    required MilkType milkType,
    required int amountMl,
    String notes = '',
  }) async {
    await _repository.updateBottle(
      id: id,
      loggedAt: loggedAt,
      milkType: milkType,
      amountMl: amountMl,
      notes: notes,
    );
    await refreshAll();
  }

  Future<void> logPump({
    required PumpSide side,
    int amountMl = 0,
    int durationMinutes = 0,
    DateTime? loggedAt,
    String notes = '',
  }) async {
    await _repository.logPump(
      side: side,
      amountMl: amountMl,
      durationMinutes: durationMinutes,
      loggedAt: loggedAt,
      notes: notes,
    );
    await refreshAll();
  }

  Future<void> updatePump({
    required int id,
    required DateTime loggedAt,
    required PumpSide side,
    int amountMl = 0,
    int durationMinutes = 0,
    String notes = '',
  }) async {
    await _repository.updatePump(
      id: id,
      loggedAt: loggedAt,
      side: side,
      amountMl: amountMl,
      durationMinutes: durationMinutes,
      notes: notes,
    );
    await refreshAll();
  }

  Future<void> logSolid({
    required String food,
    SolidPortion portion = SolidPortion.none,
    SolidReaction reaction = SolidReaction.none,
    DateTime? loggedAt,
    String notes = '',
  }) async {
    await _repository.logSolid(
      food: food,
      portion: portion,
      reaction: reaction,
      loggedAt: loggedAt,
      notes: notes,
    );
    await refreshAll();
  }

  Future<void> updateSolid({
    required int id,
    required DateTime loggedAt,
    required String food,
    SolidPortion portion = SolidPortion.none,
    SolidReaction reaction = SolidReaction.none,
    String notes = '',
  }) async {
    await _repository.updateSolid(
      id: id,
      loggedAt: loggedAt,
      food: food,
      portion: portion,
      reaction: reaction,
      notes: notes,
    );
    await refreshAll();
  }

  Future<void> logGrowth({
    int weightG = 0,
    int heightMm = 0,
    int headMm = 0,
    DateTime? loggedAt,
    String notes = '',
  }) async {
    await _repository.logGrowth(
      weightG: weightG,
      heightMm: heightMm,
      headMm: headMm,
      loggedAt: loggedAt,
      notes: notes,
    );
    await refreshAll();
  }

  Future<void> updateGrowth({
    required int id,
    required DateTime loggedAt,
    int weightG = 0,
    int heightMm = 0,
    int headMm = 0,
    String notes = '',
  }) async {
    await _repository.updateGrowth(
      id: id,
      loggedAt: loggedAt,
      weightG: weightG,
      heightMm: heightMm,
      headMm: headMm,
      notes: notes,
    );
    await refreshAll();
  }

  // --- Soft Delete & Undo ---
  Future<void> softDelete(EventKind kind, int id) async {
    await _repository.softDelete(kind, id);
    await refreshAll();
  }

  Future<void> restoreDeleted(EventKind kind, int id) async {
    await _repository.restoreDeleted(kind, id);
    await refreshAll();
  }

  @override
  void dispose() {
    _appViewModel.removeListener(_onAppSettingsChanged);
    _ticker?.cancel();
    super.dispose();
  }
}
