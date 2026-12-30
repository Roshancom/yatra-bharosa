import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the phone has a network connection (Wi-Fi, mobile data, …).
///
/// This is only a *hint*: on weak mobile signal Android often reports a
/// connection that carries no internet, and a connection can return without
/// the type changing. Sync therefore never trusts it to decide that the server
/// is reachable; it uses it to retry at once when a network appears and to
/// avoid busy retries while there is none.
abstract interface class ConnectivityMonitor {
  Future<bool> hasNetwork();

  /// Emits on every change (true = some network available), without repeats.
  Stream<bool> get changes;
}

/// [ConnectivityMonitor] over Android's ConnectivityManager
/// (`connectivity_plus`).
class PluginConnectivityMonitor implements ConnectivityMonitor {
  PluginConnectivityMonitor([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  @override
  Future<bool> hasNetwork() async {
    try {
      return _online(await _connectivity.checkConnectivity());
    } on Object {
      // Unknown: let the sync attempt find out.
      return true;
    }
  }

  @override
  Stream<bool> get changes =>
      _connectivity.onConnectivityChanged.map(_online).distinct();
}

final connectivityMonitorProvider = Provider<ConnectivityMonitor>(
  (ref) => PluginConnectivityMonitor(),
);
