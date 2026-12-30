import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/core/error/error_mapper.dart';
import 'package:yatra_bharosa/core/error/error_reporter.dart';
import 'package:yatra_bharosa/features/family/data/supabase/supabase_trip_sharing_remote.dart';

void main() {
  test('server errors are described with code and response text', () {
    expect(
      LoggingErrorReporter.describe(
        const PostgrestException(
          message: 'permission denied for function share_trip',
          code: '42501',
          details: 'Unauthorized',
        ),
      ),
      allOf(
        contains('42501'),
        contains('share_trip'),
        contains('Unauthorized'),
      ),
    );
    expect(
      LoggingErrorReporter.describe(
        const AuthException('expired', statusCode: '401', code: 'bad_jwt'),
      ),
      allOf(contains('HTTP 401'), contains('bad_jwt')),
    );
  });

  test('request URLs, which hold places, are not logged', () {
    final text = LoggingErrorReporter.describe(
      ClientException('Failed to fetch', Uri.parse('https://x.test/?q=home')),
    );
    expect(text, isNot(contains('home')));
  });

  test('a dead session asks to sign in; a missing function is a set-up '
      'problem', () {
    expect(
      ErrorMapper.map(
        const AuthException(
          'Invalid Refresh Token',
          statusCode: '400',
          code: 'refresh_token_not_found',
        ),
      ),
      isA<SessionExpiredFailure>(),
    );
    expect(
      ErrorMapper.map(
        const PostgrestException(message: 'no function', code: 'PGRST202'),
      ),
      isA<ConfigurationFailure>(),
    );
  });

  test('sharing without a session says so before asking the server', () async {
    final client = SupabaseClient('http://localhost:1', 'test-key');
    addTearDown(client.dispose);
    await expectLater(
      SupabaseTripSharingRemote(client).stopSharing('trip'),
      throwsA(isA<SessionExpiredFailure>()),
    );
  });
}
