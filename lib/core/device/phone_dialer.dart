import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the phone's dialer with a number filled in; the user places the call.
/// Returns false when the device has no dialer.
typedef PhoneDialer = Future<bool> Function(String phoneNumber);

final phoneDialerProvider = Provider<PhoneDialer>(
  (ref) => (phoneNumber) async {
    try {
      return await launchUrl(Uri(scheme: 'tel', path: phoneNumber));
    } on PlatformException {
      return false;
    }
  },
);
