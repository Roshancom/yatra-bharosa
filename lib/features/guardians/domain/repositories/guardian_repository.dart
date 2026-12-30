import '../entities/guardian.dart';

/// Source of the user's saved guardians (relatives who can follow trips).
///
/// Prototype contract. Phase P4 replaces it with invite-based, consent-checked
/// guardian links (API_DESIGN.md §3.1).
abstract interface class GuardianRepository {
  List<Guardian> getSavedGuardians();
}
