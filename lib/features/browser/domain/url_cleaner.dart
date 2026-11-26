/// Brave-grade QueryFilter and De-AMP URL Cleaner for HotTea.
///
/// Strips invasive tracking, marketing, and affiliate telemetry tokens from URLs
/// and unwraps Google AMP caches directly to publisher canonical URLs.
class UrlCleaner {
  UrlCleaner._();

  /// Known tracking query parameter keys commonly stripped by Brave Shields.
  static const Set<String> trackingParameters = {
    // Google / Analytics
    'utm_source',
    'utm_medium',
    'utm_campaign',
    'utm_term',
    'utm_content',
    'utm_id',
    'utm_source_platform',
    'utm_creative',
    'gclid',
    'gclsrc',
    'dclid',
    'gad_source',
    'gbraid',
    'wbraid',

    // Facebook / Instagram / Meta
    'fbclid',
    'fbc',
    'fbp',
    'igshid',

    // Twitter / X
    'twclid',
    'tw_source',

    // Microsoft / Bing
    'msclkid',

    // Mailchimp / Email Marketing
    'mc_eid',
    'mc_cid',

    // HubSpot
    '_hsenc',
    '_hsmi',
    'hsa_cam',
    'hsa_grp',
    'hsa_mt',
    'hsa_src',
    'hsa_ad',
    'hsa_acc',
    'hsa_net',
    'hsa_kw',
    'hsa_tgt',
    'hsa_ver',

    // Yandex
    'yclid',
    'ym_debug',

    // TikTok
    'ttclid',

    // Pinterest
    'epik',

    // General Tracking & Affiliates
    'mkt_tok',
    '_openstat',
    'wickedid',
    'otc',
    'vero_id',
    'zanpid',
    'ref_src',
    'ref_url',
    'action_object_map',
    'action_type_map',
    'action_ref_map',
  };

  /// Unwraps Google AMP and CDN AMP cache URLs to canonical publisher URLs.
  static Uri deAmp(Uri uri) {
    final host = uri.host.toLowerCase();

    // 1. Google AMP Proxy: google.com/amp/s/example.com/path or google.com/amp/example.com/path
    if (host.contains('google.') && uri.pathSegments.isNotEmpty && uri.pathSegments.first == 'amp') {
      final segments = uri.pathSegments;
      final fragment = uri.hasFragment ? '#${uri.fragment}' : '';
      if (segments.length >= 3 && segments[1] == 's') {
        final targetHost = segments[2];
        final remainingPath = segments.sublist(3).join('/');
        final query = uri.hasQuery ? '?${uri.query}' : '';
        final unwrapped = 'https://$targetHost${remainingPath.isNotEmpty ? '/$remainingPath' : ''}$query$fragment';
        return Uri.tryParse(unwrapped) ?? uri;
      } else if (segments.length >= 2) {
        final targetHost = segments[1];
        final remainingPath = segments.sublist(2).join('/');
        final query = uri.hasQuery ? '?${uri.query}' : '';
        final unwrapped = 'https://$targetHost${remainingPath.isNotEmpty ? '/$remainingPath' : ''}$query$fragment';
        return Uri.tryParse(unwrapped) ?? uri;
      }
    }

    // 2. AMP Project CDN: *.cdn.ampproject.org/c/s/example.com/...
    if (host.endsWith('.ampproject.org') && uri.pathSegments.contains('s')) {
      final sIndex = uri.pathSegments.indexOf('s');
      if (sIndex + 1 < uri.pathSegments.length) {
        final targetHost = uri.pathSegments[sIndex + 1];
        final remainingPath = uri.pathSegments.sublist(sIndex + 2).join('/');
        final query = uri.hasQuery ? '?${uri.query}' : '';
        final fragment = uri.hasFragment ? '#${uri.fragment}' : '';
        final unwrapped = 'https://$targetHost${remainingPath.isNotEmpty ? '/$remainingPath' : ''}$query$fragment';
        return Uri.tryParse(unwrapped) ?? uri;
      }
    }

    return uri;
  }

  /// Removes tracking parameters from [uri] while preserving multi-value parameters
  /// and cleanly removing `?` when all query parameters are stripped.
  static Uri stripTrackingParameters(Uri uri) {
    if (!uri.hasQuery) return uri;

    final queryParamsAll = Map<String, List<String>>.from(uri.queryParametersAll);
    var modified = false;

    final keysToRemove = <String>[];
    for (final key in queryParamsAll.keys) {
      final lowerKey = key.toLowerCase();
      if (trackingParameters.contains(lowerKey) ||
          lowerKey.startsWith('utm_') ||
          lowerKey.startsWith('hsa_')) {
        keysToRemove.add(key);
        modified = true;
      }
    }

    if (!modified) return uri;

    for (final k in keysToRemove) {
      queryParamsAll.remove(k);
    }

    if (queryParamsAll.isEmpty) {
      // Note: Uri.replace(queryParameters: null) keeps the original query in Dart!
      return Uri(
        scheme: uri.scheme,
        userInfo: uri.userInfo,
        host: uri.host,
        port: uri.hasPort ? uri.port : null,
        path: uri.path,
        fragment: uri.hasFragment ? uri.fragment : null,
      );
    }

    return uri.replace(queryParameters: queryParamsAll);
  }

  /// Performs full Brave-grade sanitization: De-AMP + Tracking Parameter Stripping.
  static Uri clean(Uri uri, {bool deAmpEnabled = true, bool stripTrackers = true}) {
    var cleaned = uri;
    if (deAmpEnabled) {
      cleaned = deAmp(cleaned);
    }
    if (stripTrackers) {
      cleaned = stripTrackingParameters(cleaned);
    }
    return cleaned;
  }
}
