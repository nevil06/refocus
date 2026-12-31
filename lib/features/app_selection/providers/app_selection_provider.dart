import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/installed_app.dart';
import '../../../core/providers/core_providers.dart';

/// Groups that one switch on the start screen blocks together.
const appGroups = {
  'youtube': 'YouTube and Shorts',
  'social': 'Social apps and reels',
  'streaming': 'Films and streaming',
  'games': 'Games',
};

class AppSelectionState {
  final List<InstalledApp> allApps;
  final List<InstalledApp> filteredApps;
  final String searchQuery;
  final bool isLoading;

  AppSelectionState({
    this.allApps = const [],
    this.filteredApps = const [],
    this.searchQuery = '',
    this.isLoading = false,
  });

  int get selectedCount => allApps.where((a) => a.isSelected).length;

  List<String> get selectedPackageNames =>
      allApps.where((a) => a.isSelected).map((a) => a.packageName).toList();

  List<InstalledApp> inGroup(String group) => allApps.where((a) => a.group == group).toList();

  AppSelectionState copyWith({
    List<InstalledApp>? allApps,
    List<InstalledApp>? filteredApps,
    String? searchQuery,
    bool? isLoading,
  }) {
    return AppSelectionState(
      allApps: allApps ?? this.allApps,
      filteredApps: filteredApps ?? this.filteredApps,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

final appSelectionProvider =
    StateNotifierProvider<AppSelectionNotifier, AppSelectionState>((ref) {
  final nativeBridge = ref.watch(nativeBridgeProvider);
  final database = ref.watch(databaseProvider);
  return AppSelectionNotifier(nativeBridge, database);
});

class AppSelectionNotifier extends StateNotifier<AppSelectionState> {
  final dynamic _nativeBridge;
  final dynamic _database;

  AppSelectionNotifier(this._nativeBridge, this._database)
      : super(AppSelectionState(isLoading: true)) {
    loadApps();
  }

  Future<void> loadApps() async {
    state = state.copyWith(isLoading: true);
    try {
      final List<InstalledApp> installedApps = await _nativeBridge.getInstalledApps();
      final savedBlockedPackages = await _database.getSelectedBlockedPackageNames();
      final savedBlockedSet = Set<String>.from(savedBlockedPackages);

      final mergedApps = installedApps.map<InstalledApp>((app) {
        final isSelected = savedBlockedSet.contains(app.packageName);
        return app.copyWith(isSelected: isSelected);
      }).toList();

      state = state.copyWith(
        allApps: mergedApps,
        filteredApps: _filter(mergedApps, state.searchQuery),
        isLoading: false,
      );
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  void search(String query) {
    state = state.copyWith(
      searchQuery: query,
      filteredApps: _filter(state.allApps, query),
    );
  }

  void toggleSelection(String packageName) {
    final updatedAll = state.allApps.map((app) {
      if (app.packageName == packageName) {
        return app.copyWith(isSelected: !app.isSelected);
      }
      return app;
    }).toList();

    state = state.copyWith(
      allApps: updatedAll,
      filteredApps: _filter(updatedAll, state.searchQuery),
    );

    // Update database immediately
    final target = updatedAll.firstWhere((a) => a.packageName == packageName);
    _database.setAppBlocked(target.packageName, target.appName, target.isSelected);
  }

  /// Selects or clears every app that [test] accepts.
  void setSelected(bool Function(InstalledApp) test, bool selected) {
    final changed = state.allApps.where((a) => test(a) && a.isSelected != selected).toList();
    if (changed.isEmpty) return;
    final updatedAll = state.allApps.map((a) => test(a) ? a.copyWith(isSelected: selected) : a).toList();
    state = state.copyWith(allApps: updatedAll, filteredApps: _filter(updatedAll, state.searchQuery));
    for (final app in changed) {
      _database.setAppBlocked(app.packageName, app.appName, selected);
    }
  }

  List<InstalledApp> _filter(List<InstalledApp> list, String query) {
    if (query.trim().isEmpty) return list;
    final q = query.toLowerCase().trim();
    return list.where((app) {
      return app.appName.toLowerCase().contains(q) ||
          app.packageName.toLowerCase().contains(q);
    }).toList();
  }
}
