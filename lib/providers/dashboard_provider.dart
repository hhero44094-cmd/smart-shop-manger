import 'package:flutter/foundation.dart';
import '../data/repositories/dashboard_repository.dart';

class DashboardProvider extends ChangeNotifier {
  DashboardProvider({DashboardRepository? dashboardRepository})
    : _dashboardRepository = dashboardRepository ?? DashboardRepository();

  final DashboardRepository _dashboardRepository;

  DashboardSummary? _summary;
  bool _isLoading = false;
  String? _errorMessage;
  int _chartDays = 7;

  DashboardSummary? get summary => _summary;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  int get chartDays => _chartDays;

  Future<void> loadDashboard({int? chartDays}) async {
    if (chartDays != null) {
      _chartDays = chartDays;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _summary = await _dashboardRepository.getDashboardSummary(
        chartDays: _chartDays,
      );
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void reset() {
    _summary = null;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}
