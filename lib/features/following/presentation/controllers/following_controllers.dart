import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../trips/domain/entities/trip_history_record.dart';
import '../../following_di.dart';

/// Demo trip history for the Abhibhavak history tab (real history of
/// shared trips is a later phase).
final abhibhavakHistoryProvider = Provider<List<TripHistoryRecord>>((ref) {
  return ref.read(followingRepositoryProvider).getAbhibhavakHistory();
});
