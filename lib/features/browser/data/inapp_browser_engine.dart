import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../domain/browser_engine.dart';
import '../domain/hottea_shield_rules.dart';
import '../domain/url_cleaner.dart';
import 'download_manager.dart';

/// Real browser engine integration backed by [InAppWebView].
///
/// Supported natively on:
/// - Web (rendered via HTML5 iframe)
/// - macOS (rendered via WKWebView / AppKitView)
/// - iOS (rendered via WKWebView / UiKitView)
/// - Android (rendered via Android System WebView)
/// - Windows (rendered via Microsoft Edge WebView2)
class InAppBrowserEngine implements BrowserEngine {
  InAppWebViewController? _webViewController;
  final InAppWebViewKeepAlive? _keepAlive = kIsWeb ? null : InAppWebViewKeepAlive();

  final _urlController = StreamController<Uri?>.broadcast();
  final _titleController = StreamController<String>.broadcast();
  final _progressController = StreamController<double>.broadcast();
  final _loadingController = StreamController<bool>.broadcast();
  final _canGoBackController = StreamController<bool>.broadcast();
  final _canGoForwardController = StreamController<bool>.broadcast();
  final _errorController = StreamController<BrowserNavigationError?>.broadcast();
  final _blockedCountController = StreamController<int>.broadcast();
  int _blockedCount = 0;

  Uri? _currentUrl;
  Uri? _pendingUrl;
  Uri? _initialRequestUrl;
  String _currentTitle = '';
  double _progress = 0.0;
  bool _isLoading = false;
  bool _canGoBack = false;
  bool _canGoForward = false;
  BrowserNavigationError? _currentError;
  bool _disposed = false;
  bool? _lastAppliedJsEnabled;
  HotTeaShieldConfig _shieldConfig;

  final Uri _initialUrl;

  @override
  final bool isPrivate;

  @override
  final BrowserPlatformCapabilities capabilities;

  void _emit<T>(StreamController<T> controller, T value) {
    if (!_disposed && !controller.isClosed) {
      controller.add(value);
    }
  }

  bool _isShieldActiveForContext([String? targetHost]) {
    if (!_shieldConfig.shieldEnabled) return false;
    final pageHost = _currentUrl?.host;
    if (pageHost != null && pageHost.isNotEmpty && !_shieldConfig.isShieldEnabledForHost(pageHost)) {
      return false;
    }
    if (targetHost != null && targetHost.isNotEmpty && !_shieldConfig.isShieldEnabledForHost(targetHost)) {
      return false;
    }
    return true;
  }

  InAppWebViewSettings _buildWebViewSettings({
    Uri? targetUrl,
    bool includeContentBlockers = true,
    bool includeInitialCacheClear = true,
  }) {
    final host = targetUrl?.host ?? _currentUrl?.host;
    final shieldForHost = _shieldConfig.isShieldEnabledForHost(host);
    final jsEnabled = !(shieldForHost && _shieldConfig.blockScripts);
    _lastAppliedJsEnabled = jsEnabled;

    return InAppWebViewSettings(
      isInspectable: false,
      javaScriptEnabled: jsEnabled,
      supportZoom: true,
      pageZoom: _zoomLevel,
      transparentBackground: false,
      incognito: isPrivate,
      cacheEnabled: !isPrivate,
      clearCache: includeInitialCacheClear ? isPrivate : null,
      clearSessionCache: includeInitialCacheClear ? isPrivate : null,
      useOnDownloadStart: true,
      allowsBackForwardNavigationGestures: true,
      allowsInlineMediaPlayback: true,
      isFraudulentWebsiteWarningEnabled: true,
      domStorageEnabled: true,
      databaseEnabled: !isPrivate,
      sharedCookiesEnabled: !isPrivate,
      // HotTea Shield & Redirection Protections
      useShouldOverrideUrlLoading: true,
      javaScriptCanOpenWindowsAutomatically: false,
      supportMultipleWindows: true,
      thirdPartyCookiesEnabled: !isPrivate && !_shieldConfig.blockThirdPartyCookies,
      contentBlockers: includeContentBlockers
          ? HotTeaShieldRules.getContentBlockers(config: _shieldConfig)
          : null,
    );
  }

  @override
  HotTeaShieldConfig get shieldConfig => _shieldConfig;

  @override
  void updateShieldConfig(HotTeaShieldConfig config) {
    if (_disposed) return;
    _shieldConfig = config;
    final controller = _webViewController;
    if (controller != null) {
      unawaited(_syncControllerShieldState(controller, config));
    }
  }

  Future<void> _syncControllerShieldState(
    InAppWebViewController controller,
    HotTeaShieldConfig config,
  ) async {
    if (_disposed) return;
    try {
      await controller.setSettings(
        settings: _buildWebViewSettings(
          includeContentBlockers: true,
          includeInitialCacheClear: false,
        ),
      );
      await controller.removeAllUserScripts();
      if (config.shieldEnabled) {
        await controller.addUserScript(
          userScript: HotTeaShieldRules.getShieldUserScript(config: config),
        );
      }
    } catch (_) {}
  }

  InAppBrowserEngine({
    Uri? initialUrl,
    BrowserPlatformCapabilities? customCapabilities,
    this.isPrivate = false,
    HotTeaShieldConfig? shieldConfig,
  })  : _initialUrl = initialUrl ?? Uri.parse('about:blank'),
        capabilities = customCapabilities ?? _resolvePlatformCapabilities(),
        _shieldConfig = shieldConfig ?? const HotTeaShieldConfig() {
    _currentUrl = _initialUrl;
  }

  static BrowserPlatformCapabilities _resolvePlatformCapabilities() {
    final String platformName = kIsWeb ? 'Web (Chrome/Browser Iframe)' : defaultTargetPlatform.name;
    final String engineName = kIsWeb
        ? 'HTML5 Iframe Container'
        : (defaultTargetPlatform == TargetPlatform.windows
            ? 'Microsoft Edge WebView2'
            : (defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS
                ? 'Apple WebKit (WKWebView)'
                : 'Android Chromium WebView'));

    return BrowserPlatformCapabilities(
      platformName: platformName,
      renderMode: BrowserRenderMode.inlineWidget,
      supportsDomExtraction: !kIsWeb, // Cross-origin iframe DOM extraction is restricted on web
      supportsScriptInjection: !kIsWeb,
      supportsCookieIsolation: true,
      supportsInlineDevTools: false,
      underlyingEngineName: engineName,
      license: 'Apache-2.0',
      notes: kIsWeb
          ? 'Web preview: Subject to browser cross-origin and X-Frame-Options policies.'
          : 'Native platform embedding with full DOM extraction capabilities.',
    );
  }

  @override
  Future<void> initialize({Uri? initialUrl}) async {
    if (_disposed) return;
    final urlToLoad = initialUrl ?? _initialUrl;
    _currentUrl = urlToLoad;
    _currentTitle = urlToLoad.toString() == 'about:blank' ? '' : (urlToLoad.host);
    _emit(_urlController, _currentUrl);
    _emit(_titleController, _currentTitle);
    _emit(_progressController, 0.0);
    _emit(_loadingController, false);
  }

  @override
  Future<void> loadUrl(Uri url) async {
    if (_disposed) return;
    clearError();
    _blockedCount = 0;
    _emit(_blockedCountController, 0);

    // Apply Brave QueryFilter and De-AMP only when Shield is enabled for this host
    final shieldActiveForHost = _shieldConfig.isShieldEnabledForHost(url.host);
    final targetUrl = shieldActiveForHost
        ? UrlCleaner.clean(
            url,
            deAmpEnabled: _shieldConfig.deAmpEnabled,
            stripTrackers: _shieldConfig.cleanUrls,
          )
        : url;

    // Scheme validation
    if (targetUrl.scheme != 'http' && targetUrl.scheme != 'https' && targetUrl.scheme != 'about') {
      _currentError = BrowserNavigationError(
        failedUrl: targetUrl,
        message: 'Unsupported protocol scheme "${targetUrl.scheme}". HotTea requires http:// or https://.',
      );
      _isLoading = false;
      _emit(_loadingController, false);
      _emit(_errorController, _currentError);
      return;
    }

    // Handle internal Start Page (about:blank) cleanly without leaving stuck loading indicators
    if (targetUrl.toString() == 'about:blank') {
      _pendingUrl = null;
      _currentUrl = targetUrl;
      _currentTitle = '';
      _isLoading = false;
      _progress = 0.0;
      _emit(_urlController, targetUrl);
      _emit(_titleController, '');
      _emit(_progressController, 0.0);
      _emit(_loadingController, false);
      if (_webViewController != null) {
        try {
          await _webViewController!.stopLoading();
        } catch (_) {}
        await _updateHistoryNavigationState();
      }
      return;
    }

    // Direct navigation to known ad/tracker domain blocked when Shield is active
    if (shieldActiveForHost &&
        _shieldConfig.blockAdsAndTrackers &&
        HotTeaShieldRules.isAdOrTracker(targetUrl)) {
      recordBlockedItem(1);
      _isLoading = false;
      _emit(_loadingController, false);
      _currentError = BrowserNavigationError(
        failedUrl: targetUrl,
        message: 'Blocked by HotTea Shield: Identified as advertising or tracker network.',
      );
      _emit(_errorController, _currentError);
      return;
    }

    _currentUrl = targetUrl;
    _emit(_urlController, targetUrl);
    _isLoading = true;
    _progress = 0.1;
    _emit(_loadingController, true);
    _emit(_progressController, 0.1);

    if (_webViewController != null) {
      _pendingUrl = null;
      try {
        final desiredJsEnabled = !(shieldActiveForHost && _shieldConfig.blockScripts);
        if (_lastAppliedJsEnabled != desiredJsEnabled) {
          await _webViewController!.setSettings(
            settings: _buildWebViewSettings(
              targetUrl: targetUrl,
              includeContentBlockers: false,
              includeInitialCacheClear: false,
            ),
          );
        }
        await _webViewController!.loadUrl(
          urlRequest: URLRequest(url: WebUri.uri(targetUrl)),
        );
      } catch (e) {
        _currentError = BrowserNavigationError(
          failedUrl: targetUrl,
          message: 'Failed to initiate navigation: $e',
        );
        _isLoading = false;
        _emit(_loadingController, false);
        _emit(_errorController, _currentError);
      }
    } else {
      _pendingUrl = targetUrl;
    }
  }

  Future<void> _syncPostHistoryNavigationState(InAppWebViewController controller) async {
    if (_disposed) return;
    // Allow WebKit BFCache / native back-forward stack to commit URL, title, and loading state
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (_disposed) return;
    try {
      final latestUrl = (await controller.getUrl())?.uriValue;
      if (!_disposed && latestUrl != null && latestUrl != _currentUrl) {
        _currentUrl = latestUrl;
        _emit(_urlController, _currentUrl);
      }
      final latestTitle = await controller.getTitle();
      if (!_disposed && latestTitle != null && latestTitle.isNotEmpty && latestTitle != _currentTitle) {
        _currentTitle = latestTitle;
        _emit(_titleController, latestTitle);
      }
      final nativeLoading = await controller.isLoading();
      if (!_disposed && !nativeLoading && _isLoading) {
        _isLoading = false;
        _progress = 1.0;
        _emit(_progressController, 1.0);
        _emit(_loadingController, false);
      }
    } catch (_) {}
    await _updateHistoryNavigationState();
  }

  @override
  Future<void> goBack() async {
    if (_disposed) return;
    clearError();
    final controller = _webViewController;
    if (controller != null) {
      try {
        final canBack = await controller.canGoBack();
        if (canBack && !_disposed) {
          await controller.goBack();
          await _syncPostHistoryNavigationState(controller);
        }
      } catch (_) {}
    }
  }

  @override
  Future<void> goForward() async {
    if (_disposed) return;
    clearError();
    final controller = _webViewController;
    if (controller != null) {
      try {
        final canForward = await controller.canGoForward();
        if (canForward && !_disposed) {
          await controller.goForward();
          await _syncPostHistoryNavigationState(controller);
        }
      } catch (_) {}
    }
  }

  @override
  Future<void> reload() async {
    if (_disposed) return;
    clearError();
    if (_currentUrl?.toString() == 'about:blank') return;
    if (_webViewController != null) {
      try {
        await _webViewController!.reload();
      } catch (_) {
        if (_currentUrl != null) {
          await loadUrl(_currentUrl!);
        }
      }
    } else if (_currentUrl != null) {
      await loadUrl(_currentUrl!);
    }
  }

  @override
  Future<void> stopLoading() async {
    if (_disposed) return;
    _isLoading = false;
    _emit(_loadingController, false);
    if (_webViewController != null) {
      try {
        await _webViewController!.stopLoading();
      } catch (_) {}
    }
  }

  @override
  Future<void> findInPage(String text, {bool forward = true}) async {
    if (_disposed || _webViewController == null || text.trim().isEmpty) return;
    try {
      final jsLiteral = jsonEncode(text);
      final backwards = !forward;
      await _webViewController!.evaluateJavascript(
        source: 'window.find($jsLiteral, false, $backwards, true, false, true, false);',
      );
    } catch (_) {}
  }

  @override
  Future<void> clearFindInPage() async {
    if (_disposed || _webViewController == null) return;
    try {
      await _webViewController!.evaluateJavascript(
        source: 'if (window.getSelection) { window.getSelection().removeAllRanges(); }',
      );
    } catch (_) {}
  }

  double _zoomLevel = 1.0;

  @override
  double get zoomLevel => _zoomLevel;

  Future<void> _applyZoom(double newZoom) async {
    if (_disposed) return;
    final previous = _zoomLevel;
    _zoomLevel = newZoom.clamp(0.25, 5.0);
    _emit(_progressController, _progress);
    final controller = _webViewController;
    if (controller == null) return;

    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final factor = (_zoomLevel / previous).clamp(0.02, 50.0);
        await controller.zoomBy(zoomFactor: factor);
      } else {
        await controller.setSettings(
          settings: _buildWebViewSettings(
            includeContentBlockers: false,
            includeInitialCacheClear: false,
          ),
        );
      }
    } catch (_) {}
  }

  @override
  Future<void> zoomIn() => _applyZoom(_zoomLevel * 1.25);

  @override
  Future<void> zoomOut() => _applyZoom(_zoomLevel * 0.8);

  @override
  Future<void> resetZoom() => _applyZoom(1.0);

  @override
  Future<void> clearCache() async {
    if (_disposed) return;
    try {
      await InAppWebViewController.clearAllCache();
    } catch (_) {}
  }

  @override
  void clearError() {
    if (_disposed) return;
    _currentError = null;
    _emit(_errorController, null);
  }

  @override
  Future<String?> extractPageContent() async {
    if (_disposed || _webViewController == null) return null;
    try {
      final html = await _webViewController!.getHtml();
      return html;
    } catch (e) {
      return 'DOM extraction unavailable: $e';
    }
  }

  @override
  Future<dynamic> evaluateJavascript(String script) async {
    if (_disposed || _webViewController == null) return null;
    try {
      return await _webViewController!.evaluateJavascript(source: script);
    } catch (_) {
      return null;
    }
  }

  Future<void> _updateHistoryNavigationState() async {
    final controller = _webViewController;
    if (_disposed || controller == null) return;
    try {
      final back = await controller.canGoBack();
      final forward = await controller.canGoForward();
      if (_disposed) return;
      _canGoBack = back;
      _canGoForward = forward;
      _emit(_canGoBackController, back);
      _emit(_canGoForwardController, forward);
    } catch (_) {}
  }

  @override
  Widget buildWidget(BuildContext context) {
    final targetInitial = _currentUrl ?? _initialUrl;
    _initialRequestUrl = targetInitial;

    return InAppWebView(
      key: ObjectKey(this),
      keepAlive: _keepAlive,
      initialUrlRequest: URLRequest(
        url: WebUri.uri(targetInitial),
      ),
      initialSettings: _buildWebViewSettings(targetUrl: targetInitial),
      initialUserScripts: UnmodifiableListView<UserScript>([
        if (_shieldConfig.shieldEnabled)
          HotTeaShieldRules.getShieldUserScript(config: _shieldConfig),
      ]),
      onCreateWindow: (controller, createWindowAction) async {
        if (_disposed) return true;
        final request = createWindowAction.request;
        final targetUrl = request.url?.uriValue;
        if (targetUrl != null) {
          // Block known malicious ad or tracking popups when Shield is active for this site
          if (_isShieldActiveForContext(targetUrl.host) &&
              _shieldConfig.blockAdsAndTrackers &&
              HotTeaShieldRules.isAdOrTracker(targetUrl)) {
            recordBlockedItem(1);
            return true;
          }
          // Same-tab redirection: load destination in the active tab without spawning external windows
          if (!_shieldConfig.shieldEnabled || _shieldConfig.keepNavigationsInSameTab) {
            final cleaned = _isShieldActiveForContext(targetUrl.host)
                ? UrlCleaner.clean(
                    targetUrl,
                    deAmpEnabled: _shieldConfig.deAmpEnabled,
                    stripTrackers: _shieldConfig.cleanUrls,
                  )
                : targetUrl;
            try {
              await controller.loadUrl(urlRequest: URLRequest(url: WebUri.uri(cleaned)));
            } catch (_) {}
            return true;
          }
        }
        return true;
      },
      shouldOverrideUrlLoading: (controller, navigationAction) async {
        if (_disposed) return NavigationActionPolicy.CANCEL;
        final uri = navigationAction.request.url?.uriValue;
        if (uri == null) return NavigationActionPolicy.ALLOW;

        final scheme = uri.scheme.toLowerCase();
        // Block external non-web protocol hijacks commonly triggered by ad networks
        if (scheme != 'http' &&
            scheme != 'https' &&
            scheme != 'about' &&
            scheme != 'data' &&
            scheme != 'blob' &&
            scheme != 'javascript') {
          return NavigationActionPolicy.CANCEL;
        }

        // Block ad network redirects attempting to hijack the active tab when Shield is enabled for this page
        if (_isShieldActiveForContext(uri.host) &&
            _shieldConfig.blockAdsAndTrackers &&
            HotTeaShieldRules.isAdOrTracker(uri)) {
          recordBlockedItem(1);
          return NavigationActionPolicy.CANCEL;
        }

        return NavigationActionPolicy.ALLOW;
      },
      onWebViewCreated: (controller) async {
        if (_disposed) return;
        _webViewController = controller;

        // Bridge to receive live blocked tracker deltas from injected Shield script
        try {
          controller.addJavaScriptHandler(
            handlerName: 'onShieldBlockedItem',
            callback: (args) {
              if (_disposed) return;
              if (args.isNotEmpty && args[0] is num) {
                final delta = (args[0] as num).toInt();
                if (delta > 0) {
                  recordBlockedItem(delta);
                }
              } else {
                recordBlockedItem(1);
              }
            },
          );
        } catch (_) {}

        if (_pendingUrl != null) {
          final target = _pendingUrl!;
          _pendingUrl = null;
          // Avoid cancelling & double-loading if initialUrlRequest already dispatched this exact URL
          if (target != _initialRequestUrl) {
            try {
              await controller.loadUrl(
                urlRequest: URLRequest(url: WebUri.uri(target)),
              );
            } catch (e) {
              if (!_disposed) {
                _currentError = BrowserNavigationError(
                  failedUrl: target,
                  message: 'Failed to load pending URL: $e',
                );
                _isLoading = false;
                _emit(_loadingController, false);
                _emit(_errorController, _currentError);
              }
            }
          }
        }
      },
      onDownloadStartRequest: (controller, downloadStartRequest) {
        if (_disposed) return;
        DownloadManager.instance.handleDownloadRequest(
          url: downloadStartRequest.url.uriValue,
          suggestedFilename: downloadStartRequest.suggestedFilename,
          contentLength: downloadStartRequest.contentLength,
          mimeType: downloadStartRequest.mimeType,
        );
      },
      onLoadStart: (controller, url) {
        if (_disposed) return;
        clearError();
        _isLoading = true;
        _emit(_loadingController, true);
        if (url != null) {
          _currentUrl = url.uriValue;
          _emit(_urlController, _currentUrl);
        }
      },
      onProgressChanged: (controller, progress) async {
        if (_disposed) return;
        _progress = progress / 100.0;
        _emit(_progressController, _progress);
        if (progress >= 100 && _isLoading) {
          try {
            final nativeLoading = await controller.isLoading();
            if (!_disposed && !nativeLoading && _isLoading) {
              _isLoading = false;
              _emit(_loadingController, false);
              await _updateHistoryNavigationState();
            }
          } catch (_) {}
        }
      },
      onLoadStop: (controller, url) async {
        if (_disposed) return;
        _isLoading = false;
        _emit(_loadingController, false);
        _progress = 1.0;
        _emit(_progressController, 1.0);
        if (url != null) {
          _currentUrl = url.uriValue;
          _emit(_urlController, _currentUrl);
        }
        await _updateHistoryNavigationState();
      },
      onTitleChanged: (controller, title) {
        if (_disposed) return;
        if (title != null && title.isNotEmpty) {
          _currentTitle = title;
          _emit(_titleController, title);
        }
      },
      onUpdateVisitedHistory: (controller, url, isReload) async {
        if (_disposed) return;
        if (url != null) {
          _currentUrl = url.uriValue;
          _emit(_urlController, _currentUrl);
        }
        try {
          final latestTitle = await controller.getTitle();
          if (!_disposed && latestTitle != null && latestTitle.isNotEmpty && latestTitle != _currentTitle) {
            _currentTitle = latestTitle;
            _emit(_titleController, latestTitle);
          }
          final nativeLoading = await controller.isLoading();
          if (!_disposed && !nativeLoading && _isLoading) {
            _isLoading = false;
            _progress = 1.0;
            _emit(_progressController, 1.0);
            _emit(_loadingController, false);
          }
        } catch (_) {}
        await _updateHistoryNavigationState();
      },
      onReceivedError: (controller, request, error) async {
        if (_disposed) return;
        final isMainFrame = request.isForMainFrame == true;
        if (!isMainFrame) {
          // Subresource (tracker, ad, image, iframe, script) failure must NEVER break the page
          return;
        }

        final desc = error.description.toLowerCase();
        // Skip user or engine cancelled navigation errors (redirects, new URL entered, WebKit -999, policy 102, plugin 204)
        if (error.type == WebResourceErrorType.CANCELLED ||
            desc.contains('cancel') ||
            desc.contains('-999') ||
            desc.contains('code=102') ||
            desc.contains('code=204') ||
            desc.contains('frameloadinterruptedbypolicychange')) {
          return;
        }

        final failedUri = request.url.uriValue;
        // On macOS, flutter_inappwebview constructs WebResourceRequest with isForMainFrame=true
        // even for blocked subframes/content-blocker rules (WebKitErrorDomain code=104).
        Uri? activeMainUri = _currentUrl;
        try {
          activeMainUri = (await controller.getUrl())?.uriValue ?? _currentUrl;
        } catch (_) {}
        if (_disposed) return;

        final isBlockedByContentBlocker =
            desc.contains('content blocker') || desc.contains('code=104');
        final isThirdPartyTracker = failedUri.host.isNotEmpty &&
            activeMainUri != null &&
            activeMainUri.host.isNotEmpty &&
            failedUri.host != activeMainUri.host &&
            HotTeaShieldRules.isAdOrTracker(failedUri);

        if (isThirdPartyTracker ||
            (isBlockedByContentBlocker &&
                activeMainUri != null &&
                failedUri.host != activeMainUri.host)) {
          recordBlockedItem(1);
          return;
        }

        _isLoading = false;
        _emit(_loadingController, false);
        _currentError = BrowserNavigationError(
          failedUrl: failedUri,
          message: error.description,
          statusCode: null,
        );
        _emit(_errorController, _currentError);
      },
      onReceivedHttpError: (controller, request, response) {
        // Intentionally no-op:
        // HTTP status codes (4xx and 5xx) return valid HTML bodies from web servers
        // (including interactive login, 404 navigation, and challenge pages).
      },
      onWebContentProcessDidTerminate: (controller) {
        if (_disposed) return;
        _isLoading = false;
        _emit(_loadingController, false);
        _currentError = BrowserNavigationError(
          failedUrl: _currentUrl,
          message: 'The webpage rendering process terminated unexpectedly. Click Try Again to reload the page.',
        );
        _emit(_errorController, _currentError);
      },
      onRenderProcessGone: (controller, detail) {
        if (_disposed) return;
        _isLoading = false;
        _emit(_loadingController, false);
        _currentError = BrowserNavigationError(
          failedUrl: _currentUrl,
          message: 'The browser renderer process exited unexpectedly. Click Try Again to reload the page.',
        );
        _emit(_errorController, _currentError);
      },
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final controller = _webViewController;
    _webViewController = null;
    if (controller != null) {
      try {
        await controller.stopLoading();
      } catch (_) {}
    }
    if (_keepAlive != null) {
      try {
        await InAppWebViewController.disposeKeepAlive(_keepAlive);
      } catch (_) {}
    }
    await _urlController.close();
    await _titleController.close();
    await _progressController.close();
    await _loadingController.close();
    await _canGoBackController.close();
    await _canGoForwardController.close();
    await _errorController.close();
    await _blockedCountController.close();
  }

  @override
  Stream<Uri?> get urlStream => _urlController.stream;

  @override
  Stream<String> get titleStream => _titleController.stream;

  @override
  Stream<double> get progressStream => _progressController.stream;

  @override
  Stream<bool> get isLoadingStream => _loadingController.stream;

  @override
  Stream<bool> get canGoBackStream => _canGoBackController.stream;

  @override
  Stream<bool> get canGoForwardStream => _canGoForwardController.stream;

  @override
  Stream<BrowserNavigationError?> get errorStream => _errorController.stream;

  @override
  Stream<int> get blockedCountStream => _blockedCountController.stream;

  @override
  Uri? get currentUrl => _currentUrl;

  @override
  String get currentTitle => _currentTitle;

  @override
  double get progress => _progress;

  @override
  bool get isLoading => _isLoading;

  @override
  bool get canGoBack => _canGoBack;

  @override
  bool get canGoForward => _canGoForward;

  @override
  BrowserNavigationError? get currentError => _currentError;

  @override
  int get blockedCount => _blockedCount;

  @override
  void recordBlockedItem([int count = 1]) {
    if (_disposed || count <= 0) return;
    _blockedCount += count;
    _emit(_blockedCountController, _blockedCount);
  }
}
