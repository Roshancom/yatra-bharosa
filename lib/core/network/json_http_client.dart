import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../config/app_env.dart';
import '../error/app_failure.dart';

/// GET requests to public JSON services (place search, routing).
class JsonHttpClient {
  JsonHttpClient(this._client, {required this.userAgent});

  static const timeout = Duration(seconds: 15);

  final http.Client _client;

  /// The public services ask apps to identify themselves.
  final String userAgent;

  /// The decoded body. Statuses in [accept] are returned to the caller; any
  /// other is a [NetworkFailure]. Failure messages never contain the URL,
  /// because it holds the user's places.
  Future<Map<String, dynamic>> get(
    Uri uri, {
    Set<int> accept = const {200},
  }) async {
    final response = await _client
        .get(
          uri,
          // Browsers send their own; a custom one would need CORS approval.
          headers: kIsWeb ? null : {'User-Agent': userAgent},
        )
        .timeout(timeout);
    if (!accept.contains(response.statusCode)) {
      throw NetworkFailure('${uri.host} answered HTTP ${response.statusCode}');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}

final jsonHttpClientProvider = Provider<JsonHttpClient>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return JsonHttpClient(
    client,
    userAgent: ref.watch(appEnvProvider).osmUserAgentPackageName,
  );
});
