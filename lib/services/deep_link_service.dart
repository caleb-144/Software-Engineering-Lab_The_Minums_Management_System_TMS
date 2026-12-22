import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

import '../state/app_state.dart';

/// Opens the right outlet + table when the app is started from a table QR code.
///
/// Supported links:
///   https://<your-site>/t/<branchId>/<table>     (the QR code, opened by Android App Links)
///   https://<your-site>/t/<branchId>             (outlet poster, no table)
///   minums://order?branch=<branchId>&table=<n>   (custom scheme, used by the landing page button)
class DeepLinkService {
  static StreamSubscription<Uri>? _sub;

  static Future<void> start(AppState state) async {
    try {
      final links = AppLinks();
      final first = await links.getInitialLink();
      if (first != null) _handle(state, first);
      _sub?.cancel();
      _sub = links.uriLinkStream.listen((u) => _handle(state, u), onError: (_) {});
    } catch (e) {
      debugPrint('Deep links unavailable: $e');
    }
  }

  static void _handle(AppState state, Uri uri) {
    final parsed = parse(uri);
    if (parsed == null) return;
    state.startTableOrder(parsed.branch, parsed.table);
  }

  /// Returns the branch id and table from a link, or null if it is not one of ours.
  static ({String branch, String table})? parse(Uri uri) {
    if (uri.scheme == 'minums') {
      final b = uri.queryParameters['branch'] ?? '';
      if (b.isEmpty) return null;
      return (branch: b, table: uri.queryParameters['table'] ?? '');
    }
    final seg = uri.pathSegments;
    if (seg.length >= 2 && seg[0] == 't') {
      return (branch: seg[1], table: seg.length >= 3 ? seg[2] : '');
    }
    return null;
  }
}
