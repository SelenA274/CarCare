import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// What happened to a link given to a [LinkOpener].
enum LinkResult { opened, offline, failed }

/// Opens the dialer, a map or navigation app outside CarCare.
abstract interface class LinkOpener {
  /// Opens a web link in its app, or in the browser when the app is not
  /// installed. Without internet nothing is opened.
  Future<LinkResult> openWeb(Uri uri);

  /// Opens the dialer with [phone]. The user starts the call.
  Future<LinkResult> dial(String phone);
}

/// [LinkOpener] of the phone.
class DeviceLinkOpener implements LinkOpener {
  const DeviceLinkOpener();

  static const Duration _lookupTimeout = Duration(seconds: 5);

  @override
  Future<LinkResult> openWeb(Uri uri) async =>
      await _isReachable(uri.host) ? _launch(uri) : LinkResult.offline;

  @override
  Future<LinkResult> dial(String phone) => _launch(
    Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^\d+*]'), '')),
  );

  /// Looks up the name of the link's own host only.
  static Future<bool> _isReachable(String host) async {
    try {
      final found = await InternetAddress.lookup(host).timeout(_lookupTimeout);
      return found.isNotEmpty;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  static Future<LinkResult> _launch(Uri uri) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      return opened ? LinkResult.opened : LinkResult.failed;
    } on PlatformException {
      return LinkResult.failed;
    }
  }
}
