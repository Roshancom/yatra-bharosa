import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/demo_binding.dart';
import '../trips/trips_di.dart';
import 'data/demo/demo_following_repository.dart';
import 'domain/repositories/following_repository.dart';

final followingRepositoryProvider = Provider<FollowingRepository>(
  (ref) => bindDemoUntilImplemented(
    ref,
    feature: 'Following',
    phase: 'P8',
    demo: () => DemoFollowingRepository(ref.watch(tripRepositoryProvider)),
  ),
);
