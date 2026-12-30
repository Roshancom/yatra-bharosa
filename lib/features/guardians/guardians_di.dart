import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/demo_binding.dart';
import 'data/demo/demo_guardian_repository.dart';
import 'domain/repositories/guardian_repository.dart';

final guardianRepositoryProvider = Provider<GuardianRepository>(
  (ref) => bindDemoUntilImplemented(
    ref,
    feature: 'Guardians',
    phase: 'P4',
    demo: DemoGuardianRepository.new,
  ),
);
