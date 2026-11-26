import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'core/persistence/sqlite_persistence_repository.dart';
import 'features/browser/data/inapp_browser_engine.dart';
import 'features/browser/presentation/widgets/browser_collections_views.dart';
import 'features/browser/presentation/widgets/browser_tab_bar.dart';
import 'features/browser/presentation/widgets/browser_toolbar.dart';
import 'features/browser/presentation/widgets/settings_and_shield_views.dart';
import 'main.dart';

final List<String> _capturedErrors = [];

T? _findWidget<T extends Widget>() {
  T? match;
  void visit(Element el) {
    if (match != null) return;
    if (el.widget is T) {
      match = el.widget as T;
      return;
    }
    el.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return match;
}

bool _hasTextWidget(String needle) {
  bool found = false;
  void visit(Element el) {
    if (found) return;
    final w = el.widget;
    if (w is Text && (w.data?.contains(needle) ?? false)) {
      found = true;
      return;
    }
    el.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}

Future<void> _waitUntil(
  String description,
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    WidgetsBinding.instance.scheduleFrame();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (predicate()) return;
  }
  throw TimeoutException('Timed out waiting for: $description');
}

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    _capturedErrors.add('FlutterError: ${details.exceptionAsString()}');
    stderr.writeln('FLUTTER_ERROR: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    _capturedErrors.add('PlatformError: $error');
    stderr.writeln('PLATFORM_ERROR: $error');
    return true;
  };

  final home = Platform.environment['HOME'] ?? Directory.systemTemp.path;
  final dbPath = '$home/hottea_real_browser_e2e_check.db';
  final phaseMarker = File('$home/hottea_real_browser_phase2.flag');
  final isPhase2 = phaseMarker.existsSync();

  if (!isPhase2) {
    final existingDb = File(dbPath);
    if (existingDb.existsSync()) existingDb.deleteSync();
  }

  final repo = SqlitePersistenceRepository(customDbPath: dbPath);
  runApp(
    HotTeaApp(
      persistenceRepository: repo,
      forceMockBrowser: false,
    ),
  );

  try {
    await _waitUntil(
      'Browser chrome mounted',
      () => _findWidget<BrowserTabBar>() != null && _findWidget<BrowserNavigationToolbar>() != null,
    );
    await Future<void>.delayed(const Duration(milliseconds: 800));

    final initialTabBar = _findWidget<BrowserTabBar>()!;
    if (initialTabBar.tabs.first.engine is! InAppBrowserEngine) {
      throw StateError(
        'Expected real InAppBrowserEngine (WKWebView), got ${initialTabBar.tabs.first.engine.runtimeType}',
      );
    }
    stdout.writeln('ENGINE_VERIFIED: ${initialTabBar.tabs.first.engine.runtimeType} (WKWebView)');

    if (!isPhase2) {
      // Enable session restoration via Settings UI
      _findWidget<BrowserNavigationToolbar>()!.onMenuAction(BrowserMenuAction.settings);
      await _waitUntil('Settings view mounted', () => _findWidget<BrowserSettingsView>() != null);
      _findWidget<BrowserSettingsView>()!.onToggleRestoreSession(true);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _findWidget<BrowserNavigationToolbar>()!.onMenuAction(BrowserMenuAction.settings);
      await Future<void>.delayed(const Duration(milliseconds: 200));

      // 1. Open Google
      {
        final toolbar = _findWidget<BrowserNavigationToolbar>()!;
        toolbar.urlController.text = 'https://www.google.com';
        toolbar.onSubmitted('https://www.google.com');
        await _waitUntil('Google finished loading in WKWebView', () {
          final tab = _findWidget<BrowserNavigationToolbar>()!.activeTab;
          final host = tab.currentUrl?.host ?? '';
          return host.contains('google.') && !tab.isLoading;
        });
        final tab = _findWidget<BrowserNavigationToolbar>()!.activeTab;
        if (tab.error != null) throw StateError('Google load error: ${tab.error}');
        final jsHost = await tab.engine.evaluateJavascript('window.location.hostname');
        stdout.writeln(
          '[CHECK 1 PASS] Opened Google: url=${tab.currentUrl}, title="${tab.currentTitle}", jsHost=$jsHost',
        );
      }

      // 2. Perform a search
      {
        final toolbar = _findWidget<BrowserNavigationToolbar>()!;
        toolbar.urlController.text = 'flutter framework';
        toolbar.onSubmitted('flutter framework');
        await _waitUntil('Search results loaded in WKWebView', () {
          final tab = _findWidget<BrowserNavigationToolbar>()!.activeTab;
          final host = tab.currentUrl?.host ?? '';
          return host.contains('duckduckgo.com') && !tab.isLoading;
        });
        final tab = _findWidget<BrowserNavigationToolbar>()!.activeTab;
        if (tab.error != null) throw StateError('Search load error: ${tab.error}');
        stdout.writeln(
          '[CHECK 2 PASS] Performed search: url=${tab.currentUrl}, title="${tab.currentTitle}"',
        );
      }

      // 3. Open a website (bare domain -> https)
      {
        final toolbar = _findWidget<BrowserNavigationToolbar>()!;
        toolbar.urlController.text = 'example.com';
        toolbar.onSubmitted('example.com');
        await _waitUntil('example.com loaded in WKWebView', () {
          final tab = _findWidget<BrowserNavigationToolbar>()!.activeTab;
          return tab.currentUrl?.host == 'example.com' &&
              !tab.isLoading &&
              tab.currentTitle.isNotEmpty;
        });
        final toolbarAfter = _findWidget<BrowserNavigationToolbar>()!;
        final tab = toolbarAfter.activeTab;
        if (tab.error != null) throw StateError('Website load error: ${tab.error}');
        stdout.writeln(
          '[CHECK 3 PASS] Opened website: url=${tab.currentUrl}, title="${tab.currentTitle}", addressBar="${toolbarAfter.urlController.text}"',
        );
      }

      // 4. Navigate backward and forward
      {
        final tab = _findWidget<BrowserNavigationToolbar>()!.activeTab;
        if (!tab.canGoBack) throw StateError('Expected canGoBack == true on example.com');
        await tab.goBack();
        await _waitUntil('Navigated backward to search page', () {
          final cur = _findWidget<BrowserNavigationToolbar>()!.activeTab;
          return (cur.currentUrl?.host.contains('duckduckgo.com') ?? false) && !cur.isLoading;
        });
        final afterBack = _findWidget<BrowserNavigationToolbar>()!.activeTab;
        if (!afterBack.canGoForward) {
          throw StateError('Expected canGoForward == true after goBack()');
        }
        await afterBack.goForward();
        await _waitUntil('Navigated forward back to example.com', () {
          final cur = _findWidget<BrowserNavigationToolbar>()!.activeTab;
          return cur.currentUrl?.host == 'example.com' && !cur.isLoading;
        });
        stdout.writeln(
          '[CHECK 4 PASS] Backward & forward navigation verified: url=${_findWidget<BrowserNavigationToolbar>()!.activeTab.currentUrl}',
        );
      }

      // 5. Open multiple tabs
      {
        _findWidget<BrowserTabBar>()!.onNewTab();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        final toolbar = _findWidget<BrowserNavigationToolbar>()!;
        toolbar.urlController.text = 'https://www.iana.org/help/example-domains';
        toolbar.onSubmitted('https://www.iana.org/help/example-domains');
        await _waitUntil('Second tab (iana.org) loaded', () {
          final tab = _findWidget<BrowserNavigationToolbar>()!.activeTab;
          return (tab.currentUrl?.host.contains('iana.org') ?? false) && !tab.isLoading;
        });
        final tabCount = _findWidget<BrowserTabBar>()!.tabs.length;
        if (tabCount != 2) throw StateError('Expected 2 tabs, found $tabCount');
        stdout.writeln('[CHECK 5 PASS] Opened multiple tabs: count=$tabCount');
      }

      // 6. Switch between tabs
      {
        _findWidget<BrowserTabBar>()!.onSelectTab(0);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        final toolbar0 = _findWidget<BrowserNavigationToolbar>()!;
        if (!toolbar0.urlController.text.contains('example.com') || !toolbar0.activeTab.canGoBack) {
          throw StateError(
            'Tab 0 state corrupted on switch: addr=${toolbar0.urlController.text}, canGoBack=${toolbar0.activeTab.canGoBack}',
          );
        }
        _findWidget<BrowserTabBar>()!.onSelectTab(1);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        final toolbar1 = _findWidget<BrowserNavigationToolbar>()!;
        if (!toolbar1.urlController.text.contains('iana.org')) {
          throw StateError('Tab 1 state corrupted on switch: addr=${toolbar1.urlController.text}');
        }
        stdout.writeln(
          '[CHECK 6 PASS] Switched between tabs with independent WKWebView KeepAlive state intact',
        );
      }

      // 7. Close tabs
      {
        _findWidget<BrowserTabBar>()!.onNewTab();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (_findWidget<BrowserTabBar>()!.tabs.length != 3) {
          throw StateError('Expected 3 tabs before close');
        }
        _findWidget<BrowserTabBar>()!.onCloseTab(2);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        final barAfter = _findWidget<BrowserTabBar>()!;
        if (barAfter.tabs.length != 2 || barAfter.activeTabIndex != 1) {
          throw StateError(
            'Unexpected tab state after close: len=${barAfter.tabs.length}, active=${barAfter.activeTabIndex}',
          );
        }
        stdout.writeln('[CHECK 7 PASS] Closed tab cleanly without affecting active tab');
      }

      // 8. Create a private tab
      {
        _findWidget<BrowserNavigationToolbar>()!.onMenuAction(BrowserMenuAction.newPrivateTab);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        final privToolbar = _findWidget<BrowserNavigationToolbar>()!;
        if (!privToolbar.activeTab.isPrivate) {
          throw StateError('Expected active tab to be private');
        }
        privToolbar.urlController.text = 'https://www.rfc-editor.org';
        privToolbar.onSubmitted('https://www.rfc-editor.org');
        await _waitUntil('Private tab (rfc-editor.org) loaded', () {
          final tab = _findWidget<BrowserNavigationToolbar>()!.activeTab;
          return (tab.currentUrl?.host.contains('rfc-editor.org') ?? false) && !tab.isLoading;
        });
        await Future<void>.delayed(const Duration(milliseconds: 400));
        final hist = await repo.getHistory();
        if (hist.any((h) => h.url.host.contains('rfc-editor.org'))) {
          throw StateError('Private tab URL leaked into SQLite history!');
        }
        stdout.writeln(
          '[CHECK 8 PASS] Private tab isolated: loaded rfc-editor.org without persisting to history',
        );
      }

      // 9. Add a bookmark
      {
        _findWidget<BrowserTabBar>()!.onSelectTab(0);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        _findWidget<BrowserNavigationToolbar>()!.onToggleBookmark();
        await _waitUntil(
          'Bookmark persisted and reflected in toolbar',
          () => _findWidget<BrowserNavigationToolbar>()!.isCurrentUrlBookmarked,
        );
        final bookmarks = await repo.getBookmarks();
        if (!bookmarks.any((b) => b.url.host == 'example.com')) {
          throw StateError('Bookmark missing from SQLite bookmarks table');
        }
        stdout.writeln('[CHECK 9 PASS] Added bookmark persisted to SQLite: ${bookmarks.first.url}');
      }

      // 10. Open browsing history
      {
        _findWidget<BrowserNavigationToolbar>()!.onMenuAction(BrowserMenuAction.history);
        await _waitUntil('HistoryListView mounted', () => _findWidget<HistoryListView>() != null);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        final historyView = _findWidget<HistoryListView>()!;
        if (historyView.history.isEmpty || !_hasTextWidget('Today')) {
          throw StateError('History UI did not render Today section or history entries');
        }
        if (historyView.history.any((h) => h.url.host.contains('rfc-editor.org'))) {
          throw StateError('History UI displayed private tab URL');
        }
        stdout.writeln(
          '[CHECK 10 PASS] Browsing history UI verified (${historyView.history.length} non-private visits under Today)',
        );
      }

      if (_capturedErrors.isNotEmpty) {
        throw StateError('Runtime errors occurred in Phase 1: ${_capturedErrors.join("; ")}');
      }

      await Future<void>.delayed(const Duration(milliseconds: 600));
      phaseMarker.writeAsStringSync('ready');
      await repo.close();
      stdout.writeln('[CHECK 11 READY] Exiting Phase 1 cleanly to restart application...');
      exit(0);
    } else {
      // Phase 2: Verify restart, session restoration, bookmarks, history, private exclusion
      await _waitUntil('Restored tabs created from SQLite session', () {
        final bar = _findWidget<BrowserTabBar>();
        return bar != null && bar.tabs.length == 2;
      });
      await _waitUntil('Restored tabs finished loading in WKWebView', () {
        final bar = _findWidget<BrowserTabBar>()!;
        return bar.tabs.every((t) => t.currentUrl != null && !t.isLoading);
      });
      await Future<void>.delayed(const Duration(milliseconds: 500));

      final bar = _findWidget<BrowserTabBar>()!;
      final toolbar = _findWidget<BrowserNavigationToolbar>()!;
      final hosts = bar.tabs.map((t) => t.currentUrl?.host ?? '').toList();

      if (hosts.length != 2 ||
          hosts[0] != 'example.com' ||
          !hosts[1].contains('iana.org') ||
          hosts.any((h) => h.contains('rfc-editor.org'))) {
        throw StateError('Unexpected restored session tabs: $hosts');
      }
      if (bar.activeTabIndex != 0) {
        throw StateError('Expected activeTabIndex == 0 after restore, got ${bar.activeTabIndex}');
      }
      if (!toolbar.isCurrentUrlBookmarked) {
        throw StateError('Expected bookmarked state on restored example.com tab');
      }

      final bookmarks = await repo.getBookmarks();
      final history = await repo.getHistory();
      if (bookmarks.isEmpty || history.isEmpty) {
        throw StateError(
          'Expected persisted bookmarks and history across restart (bookmarks=${bookmarks.length}, history=${history.length})',
        );
      }
      if (_capturedErrors.isNotEmpty) {
        throw StateError('Runtime errors occurred in Phase 2: ${_capturedErrors.join("; ")}');
      }

      stdout.writeln('[CHECK 11 PASS] Application restarted cleanly as a new macOS process');
      stdout.writeln(
        '[CHECK 12 PASS] Verified session restoration: tabs=$hosts, activeIndex=${bar.activeTabIndex}, bookmarks=${bookmarks.length}, history=${history.length} (private tab excluded)',
      );

      // Clean up temporary files
      await repo.close();
      if (phaseMarker.existsSync()) phaseMarker.deleteSync();
      final dbFile = File(dbPath);
      if (dbFile.existsSync()) dbFile.deleteSync();
      exit(0);
    }
  } catch (e, st) {
    stderr.writeln('REAL_BROWSER_CHECK_FAILED: $e\n$st');
    try {
      if (phaseMarker.existsSync()) phaseMarker.deleteSync();
      final dbFile = File(dbPath);
      if (dbFile.existsSync()) dbFile.deleteSync();
    } catch (_) {}
    exit(1);
  }
}
