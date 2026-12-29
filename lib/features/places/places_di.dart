import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/demo_binding.dart';
import 'data/demo/demo_place_repository.dart';
import 'domain/repositories/place_repository.dart';

final placeRepositoryProvider = Provider<PlaceRepository>(
  (ref) => bindDemoUntilImplemented(
    ref,
    feature: 'Places',
    phase: 'P5',
    demo: DemoPlaceRepository.new,
  ),
);
