import '../../domain/entities/guardian.dart';
import '../../domain/repositories/guardian_repository.dart';

/// DEMO ONLY: returns fixed sample data from the v1 prototype. Selected only
/// when `USE_DEMO_DATA=true` (see `core/config/app_env.dart`) and replaced by a
/// Supabase/Drift implementation in roadmap phase P4.
class DemoGuardianRepository implements GuardianRepository {
  @override
  List<Guardian> getSavedGuardians() {
    return const [
      Guardian(
        id: 'sunita',
        name: 'Sunita',
        relation: 'Mother',
        phoneNumber: '+977 9841000001',
      ),
      Guardian(
        id: 'rajan',
        name: 'Rajan',
        relation: 'Brother',
        phoneNumber: '+977 9841000002',
      ),
      Guardian(
        id: 'anita',
        name: 'Anita',
        relation: 'Friend',
        phoneNumber: '+977 9841000003',
      ),
    ];
  }
}
