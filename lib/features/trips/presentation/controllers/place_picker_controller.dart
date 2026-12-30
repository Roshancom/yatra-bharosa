import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/geo_point.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../places/domain/entities/place.dart';
import '../../../places/places_di.dart';
import '../../trips_di.dart';
import 'trip_tracking_controllers.dart';

@immutable
class PlacePickerState {
  const PlacePickerState({
    this.query = '',
    this.results,
    this.point,
    this.place,
    this.addressUnavailable = false,
    this.locating = false,
    this.locationProblem,
    this.noFix = false,
  });

  /// What is being searched; empty when the suggestions are closed.
  final String query;

  /// Suggestions for [query]; null while there is no search.
  final AsyncValue<List<Place>>? results;

  /// Where the pin is; null until the user chooses a point.
  final GeoPoint? point;

  /// What can be confirmed; null while the address of [point] is looked up.
  final Place? place;

  /// The address lookup failed, so [place] only has coordinates.
  final bool addressUnavailable;

  /// Waiting for the phone's GPS position.
  final bool locating;
  final LocationAccessProblem? locationProblem;

  /// Location is allowed, but no position was found in time.
  final bool noFix;

  bool get resolving => point != null && place == null;

  PlacePickerState copyWith({
    String? query,
    AsyncValue<List<Place>>? Function()? results,
    GeoPoint? point,
    Place? Function()? place,
    bool? addressUnavailable,
    bool? locating,
    LocationAccessProblem? Function()? locationProblem,
    bool? noFix,
  }) => PlacePickerState(
    query: query ?? this.query,
    results: results == null ? this.results : results(),
    point: point ?? this.point,
    place: place == null ? this.place : place(),
    addressUnavailable: addressUnavailable ?? this.addressUnavailable,
    locating: locating ?? this.locating,
    locationProblem: locationProblem == null
        ? this.locationProblem
        : locationProblem(),
    noFix: noFix ?? this.noFix,
  );
}

/// State of the full-screen place picker, opened on [initial].
///
/// Requests can finish out of order, so each kind carries a number and only
/// the answer to the latest one is used.
class PlacePickerController extends Notifier<PlacePickerState> {
  PlacePickerController(this.initial);

  final Place? initial;

  /// Waits for a pause in typing or dragging: the services are shared.
  static const searchDelay = Duration(milliseconds: 400);
  static const addressDelay = Duration(milliseconds: 600);
  static const minQueryLength = 2;

  Timer? _searchTimer;
  Timer? _addressTimer;
  int _search = 0;
  int _selection = 0;

  @override
  PlacePickerState build() {
    ref.onDispose(() {
      _searchTimer?.cancel();
      _addressTimer?.cancel();
    });
    return initial?.point == null
        ? const PlacePickerState()
        : PlacePickerState(point: initial!.point, place: initial);
  }

  void search(String text) {
    final query = text.trim();
    if (query == state.query) return;
    _searchTimer?.cancel();
    final id = ++_search;
    if (query.length < minQueryLength) {
      state = state.copyWith(query: query, results: () => null);
      return;
    }
    state = state.copyWith(query: query, results: () => const AsyncLoading());
    _searchTimer = Timer(searchDelay, () => _runSearch(id, query));
  }

  void retrySearch() {
    if (state.query.length < minQueryLength) return;
    state = state.copyWith(results: () => const AsyncLoading());
    unawaited(_runSearch(++_search, state.query));
  }

  Future<void> _runSearch(int id, String query) async {
    final results = await AsyncValue.guard(
      () => ref.read(placeSearchRepositoryProvider).search(query),
    );
    if (ref.mounted && id == _search) {
      state = state.copyWith(results: () => results);
    }
  }

  void closeSearch() {
    _searchTimer?.cancel();
    _search++;
    state = state.copyWith(query: '', results: () => null);
  }

  /// A suggestion was chosen: its name and address are already known.
  void selectResult(Place place) {
    closeSearch();
    _beginSelection();
    state = state.copyWith(point: place.point, place: () => place);
  }

  /// The pin was moved to [point] by tapping or dragging the map.
  void movePin(GeoPoint point) {
    if (point == state.point) return;
    final id = _beginSelection();
    state = state.copyWith(point: point, place: () => null);
    _addressTimer = Timer(addressDelay, () => _lookUpAddress(id, point));
  }

  int _beginSelection() {
    _addressTimer?.cancel();
    state = state.copyWith(
      addressUnavailable: false,
      locating: false,
      locationProblem: () => null,
      noFix: false,
    );
    return ++_selection;
  }

  Future<void> _lookUpAddress(int id, GeoPoint point) async {
    Place? place;
    var failed = false;
    try {
      place = await ref.read(placeSearchRepositoryProvider).reverse(point);
    } on AppFailure {
      failed = true;
    }
    if (!ref.mounted || id != _selection) return;
    state = state.copyWith(
      place: () => place ?? Place.pinned(point),
      addressUnavailable: failed,
    );
  }

  /// Moves the pin to the phone's position, asking for permission if needed.
  /// Returns that position, or null when it is unavailable or the user chose
  /// something else meanwhile.
  Future<GeoPoint?> useCurrentLocation() async {
    if (state.locating) return null;
    final id = _beginSelection();
    state = state.copyWith(locating: true);
    try {
      final problem = await ref.read(locationAccessProvider.notifier).request();
      if (problem != null) throw LocationAccessFailure(problem);
      final fix = await ref.read(locationServiceProvider).currentFix();
      if (!ref.mounted || id != _selection) return null;
      final point = GeoPoint(fix.latitude, fix.longitude);
      state = state.copyWith(locating: false, point: point, place: () => null);
      unawaited(_lookUpAddress(id, point));
      return point;
    } catch (error) {
      if (!ref.mounted || id != _selection) return null;
      final failure = ErrorMapper.map(error);
      state = state.copyWith(
        locating: false,
        locationProblem: () =>
            failure is LocationAccessFailure ? failure.problem : null,
        noFix: failure is! LocationAccessFailure,
      );
      // A lookup interrupted by this request still has to finish.
      if (state.point case final point? when state.place == null) {
        unawaited(_lookUpAddress(id, point));
      }
      return null;
    }
  }
}

final placePickerProvider = NotifierProvider.autoDispose
    .family<PlacePickerController, PlacePickerState, Place?>(
      PlacePickerController.new,
    );
