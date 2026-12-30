import 'dart:async';

import 'package:yatra_bharosa/core/network/connectivity_monitor.dart';

/// Connectivity the test switches on and off.
class FakeConnectivityMonitor implements ConnectivityMonitor {
  FakeConnectivityMonitor({this._online = true});

  bool _online;
  final _changes = StreamController<bool>.broadcast();

  bool get online => _online;

  set online(bool value) {
    if (value == _online) return;
    _online = value;
    _changes.add(value);
  }

  @override
  Future<bool> hasNetwork() async => _online;

  @override
  Stream<bool> get changes => _changes.stream;
}
