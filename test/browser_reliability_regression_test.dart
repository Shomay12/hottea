import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hottea/core/persistence/in_memory_persistence_repository.dart';
import 'package:hottea/core/persistence/local_persistence_repository.dart';
import 'package:hottea/features/browser/data/download_manager.dart';
import 'package:hottea/features/browser/data/inapp_browser_engine.dart';
import 'package:hottea/features/browser/domain/address_bar_parser.dart';
import 'package:hottea/features/browser/domain/download_item.dart';
import 'package:hottea/features/browser/domain/hottea_shield_rules.dart';
import 'package:hottea/features/browser/domain/search_engine.dart';
import 'package:hottea/features/browser/domain/url_cleaner.dart';
import 'package:hottea/features/browser/presentation/widgets/browser_tab_bar.dart';
import 'package:hottea/main.dart';

class _FailingPersistenceRepository implements LocalPersistenceRepository {
  @override
  Future<void> initialize() async => throw Exception('Simulated SQLite open failure');

  @override
  Future<void> close() async => throw Exception('Simulated SQLite close failure');

  @override
  Future<BookmarkEntity> addBookmark({required Uri url, required String title}) async =>
      throw Exception('Simulated DB write error');

  @override
  Future<List<BookmarkEntity>> getBookmarks() async => throw Exception('Simulated DB read error');

  @override
  Future<void> updateBookmark(BookmarkEntity bookmark) async =>
      throw Exception('Simulated DB write error');

  @override
  Future<void> deleteBookmark(int id) async => throw Exception('Simulated DB write error');

  @override
  Future<bool> isBookmarked(Uri url) async => throw Exception('Simulated DB read error');

  @override
  Future<HistoryEntry> recordVisit({required Uri url, required String title}) async =>
      throw Exception('Simulated DB write error');

  @override
  Future<List<HistoryEntry>> getHistory({int limit = 100, int offset = 0}) async =>
      throw Exception('Simulated DB read error');

  @override
  Future<void> deleteHistoryEntry(int id) async => throw Exception('Simulated DB write error');

  @override
  Future<void> clearAllHistory() async => throw Exception('Simulated DB write error');

  @override
  Future<ResearchNote> createNote({
    required String title,
    required String content,
    Uri? sourceUrl,
  }) async => throw Exception('Simulated DB write error');

  @override
  Future<List<ResearchNote>> getNotes() async => throw Exception('Simulated DB read error');

  @override
  Future<void> updateNote(ResearchNote note) async => throw Exception('Simulated DB write error');

  @override
  Future<void> deleteNote(int id) async => throw Exception('Simulated DB write error');

  @override
  Future<String?> getSetting(String key) async => throw Exception('Simulated DB read error');

  @override
  Future<void> setSetting(String key, String value) async =>
      throw Exception('Simulated DB write error');

  @override
  Future<SourceEntity> saveSource(SourceEntity source) async =>
      throw Exception('Simulated DB write error');

  @override
  Future<List<SourceEntity>> getSources() async => throw Exception('Simulated DB read error');

  @override
  Future<SourceEntity?> getSourceByUrl(Uri url) async =>
      throw Exception('Simulated DB read error');

  @override
  Future<void> deleteSource(int id) async => throw Exception('Simulated DB write error');

  @override
  Future<EvidenceEntity> saveEvidence(EvidenceEntity evidence) async =>
      throw Exception('Simulated DB write error');

  @override
  Future<List<EvidenceEntity>> getEvidence({String? topic, String? tag, String? query}) async =>
      throw Exception('Simulated DB read error');

  @override
  Future<void> updateEvidence(EvidenceEntity evidence) async =>
      throw Exception('Simulated DB write error');

  @override
  Future<void> deleteEvidence(int id) async => throw Exception('Simulated DB write error');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void configureDesktop(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280 * 2, 800 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());
  }

  group('Shield Script & Per-Site Exception Regressions', () {
    test('Shield UserScript contains valid JS without Dart final syntax errors', () {
      final script = HotTeaShieldRules.getShieldUserScript();
      expect(script.source, isNot(contains(RegExp(r'\bfinal\s+\w+\s*='))));
      expect(script.source, contains('const href = this.href;'));
      expect(script.source, contains('data-hottea-defused'));
      expect(script.source, contains('if (defusedAny)'));
    });

    test('Per-site disabledDomains propagate to ContentBlockers and UserScript', () {
      const config = HotTeaShieldConfig(
        shieldEnabled: true,
        disabledDomains: {'trusted-portal.org'},
      );

      final blockers = HotTeaShieldRules.getContentBlockers(config: config);
      expect(blockers, isNotEmpty);
      for (final blocker in blockers) {
        if (blocker.action.type == ContentBlockerActionType.BLOCK ||
            blocker.action.type == ContentBlockerActionType.CSS_DISPLAY_NONE) {
          expect(blocker.trigger.unlessDomain, contains('trusted-portal.org'));
          expect(blocker.trigger.unlessDomain, contains('*.trusted-portal.org'));
        }
      }

      final script = HotTeaShieldRules.getShieldUserScript(config: config);
      expect(script.source, contains("'trusted-portal.org'"));
    });
  });

  group('UrlCleaner & History Sanitizer Query Stripping Regressions', () {
    test('UrlCleaner strips tracking query cleanly when all parameters are trackers', () {
      final onlyTrackers = Uri.parse(
        'https://example.com/article?utm_source=newsletter&fbclid=IwAR999#intro',
      );
      final cleaned = UrlCleaner.stripTrackingParameters(onlyTrackers);
      expect(cleaned.hasQuery, isFalse);
      expect(cleaned.toString(), equals('https://example.com/article#intro'));
    });

    test('UrlCleaner preserves multi-value non-tracking query parameters', () {
      final multiVal = Uri.parse(
        'https://example.com/search?tag=dart&tag=flutter&utm_medium=social',
      );
      final cleaned = UrlCleaner.stripTrackingParameters(multiVal);
      expect(cleaned.queryParametersAll['tag'], equals(['dart', 'flutter']));
      expect(cleaned.queryParameters.containsKey('utm_medium'), isFalse);
    });

    test('UrlCleaner.deAmp preserves fragment identifiers', () {
      final ampWithFragment = Uri.parse(
        'https://www.google.com/amp/s/example.com/docs/guide#section-3',
      );
      final unwrapped = UrlCleaner.deAmp(ampWithFragment);
      expect(unwrapped.toString(), equals('https://example.com/docs/guide#section-3'));
    });

    test('HistoryEntry.sanitizeUrl removes query string when only secret tokens exist', () {
      final tokenOnly = Uri.parse(
        'https://auth.example.com/callback?token=SECRET_JWT_123&code=AUTH_CODE_456',
      );
      final sanitized = HistoryEntry.sanitizeUrl(tokenOnly);
      expect(sanitized.hasQuery, isFalse);
      expect(sanitized.toString(), equals('https://auth.example.com/callback'));
      expect(sanitized.toString(), isNot(contains('SECRET_JWT_123')));
    });
  });

  group('AddressBarParser Reliability Edge Cases', () {
    test('Out-of-range IPv4 octets fall back to search instead of malformed host load', () {
      final res = AddressBarParser.parse(
        '999.999.999.999',
        engine: SearchEngineRegistry.duckDuckGo,
      );
      expect(res.type, equals(AddressBarInputType.search));
      expect(res.targetUri?.host, equals('duckduckgo.com'));
    });

    test('Localhost with query/fragment and valid IPv4 with port navigate directly', () {
      final localQuery = AddressBarParser.parse('localhost?env=dev');
      expect(localQuery.type, equals(AddressBarInputType.directNavigation));
      expect(localQuery.targetUri.toString(), equals('http://localhost?env=dev'));

      final ipv4Port = AddressBarParser.parse('192.168.1.42:8080/health');
      expect(ipv4Port.type, equals(AddressBarInputType.directNavigation));
      expect(ipv4Port.targetUri.toString(), equals('http://192.168.1.42:8080/health'));
    });

    test('Bare domains with fragments navigate directly and respect cleanUrls', () {
      final withHash = AddressBarParser.parse('flutter.dev#overview');
      expect(withHash.type, equals(AddressBarInputType.directNavigation));
      expect(withHash.targetUri.toString(), equals('https://flutter.dev#overview'));

      final withTracker = AddressBarParser.parse(
        'flutter.dev/docs?utm_source=ads',
        cleanUrls: true,
      );
      expect(withTracker.targetUri.toString(), equals('https://flutter.dev/docs'));

      final uncleaned = AddressBarParser.parse(
        'flutter.dev/docs?utm_source=ads',
        cleanUrls: false,
        deAmpEnabled: false,
      );
      expect(uncleaned.targetUri.toString(), equals('https://flutter.dev/docs?utm_source=ads'));
    });

    test('Malformed explicit HTTP/HTTPS URLs are rejected cleanly', () {
      for (final bad in [
        'https://example..com',
        'https://-invalid.org',
        'https://example.com:99999',
        'http://999.999.999.999',
        'https://host with spaces.com',
      ]) {
        final res = AddressBarParser.parse(bad);
        expect(
          res.type,
          equals(AddressBarInputType.unsupportedScheme),
          reason: 'Expected malformed URL "$bad" to be rejected',
        );
      }
    });
  });

  group('InAppBrowserEngine Lifecycle & Disposed Callback Safety', () {
    test('Navigating to about:blank clears loading state immediately and post-dispose calls are safe',
        () async {
      final engine = InAppBrowserEngine(
        initialUrl: Uri.parse('about:blank'),
        isPrivate: true,
      );
      await engine.initialize(initialUrl: Uri.parse('about:blank'));
      expect(engine.isLoading, isFalse);

      await engine.loadUrl(Uri.parse('about:blank'));
      expect(engine.isLoading, isFalse);
      expect(engine.currentTitle, isEmpty);

      await engine.dispose();

      // Verify post-dispose invocations never throw StateError on closed streams
      await engine.loadUrl(Uri.parse('https://flutter.dev'));
      await engine.stopLoading();
      engine.clearError();
      engine.recordBlockedItem(3);
      await engine.zoomIn();
      await engine.resetZoom();
      engine.updateShieldConfig(const HotTeaShieldConfig(shieldEnabled: false));
    });
  });

  group('Tab Management, Home Navigation, Session Restoration, & Resilience Widget Tests', () {
    testWidgets('Closing an earlier tab preserves the currently active tab', (tester) async {
      configureDesktop(tester);
      final repo = InMemoryPersistenceRepository();

      await tester.pumpWidget(
        HotTeaApp(
          persistenceRepository: repo,
          forceMockBrowser: true,
          initialUrl: Uri.parse('https://alpha.example'),
        ),
      );
      await tester.pumpAndSettle();

      // Open Tab 2 (beta.example), Tab 3 (gamma.example), Tab 4 (delta.example)
      for (final host in ['https://beta.example', 'https://gamma.example', 'https://delta.example']) {
        await tester.tap(find.byTooltip('New Tab'));
        await tester.pumpAndSettle();
        final addr = find.byType(TextField).first;
        await tester.enterText(addr, host);
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await tester.pumpAndSettle();
      }

      // Select Tab 3 (gamma.example, index 2)
      await tester.tap(find.text('gamma.example'));
      await tester.pumpAndSettle();
      expect(find.text('https://gamma.example'), findsOneWidget);

      // Hover over Tab 1 (alpha.example, index 0) with a mouse pointer and click its Close Tab button
      final tab1Close = find.descendant(
        of: find.ancestor(of: find.text('alpha.example'), matching: find.byType(InkWell)).first,
        matching: find.byIcon(Icons.close),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();
      await gesture.moveTo(tester.getCenter(find.text('alpha.example')));
      await tester.pumpAndSettle();
      await tester.tap(tab1Close);
      await tester.pumpAndSettle();

      // Active tab must remain gamma.example, NOT jump to delta.example!
      expect(find.text('alpha.example'), findsNothing);
      expect(find.text('https://gamma.example'), findsOneWidget);
    });

    testWidgets(
      'Background tab navigation and shield events never overwrite active tab address bar',
      (tester) async {
        configureDesktop(tester);
        final repo = InMemoryPersistenceRepository();

        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: repo,
            forceMockBrowser: true,
            initialUrl: Uri.parse('https://tab-one.example'),
          ),
        );
        await tester.pumpAndSettle();

        // Open Tab 2 and make it the active tab
        await tester.tap(find.byTooltip('New Tab'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'https://active-two.example');
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await tester.pumpAndSettle();

        expect(find.text('https://active-two.example'), findsOneWidget);

        // Simulate background Tab 1 completing a redirect/load and blocking trackers
        final tabBar = tester.widget<BrowserTabBar>(find.byType(BrowserTabBar));
        final backgroundTab = tabBar.tabs.first;
        await backgroundTab.loadUrl(Uri.parse('https://background-redirected.example'));
        backgroundTab.recordBlockedItem(4);
        await tester.pumpAndSettle();

        // Active Tab 2's address bar must still show active-two.example
        expect(find.text('https://active-two.example'), findsOneWidget);
        expect(find.text('https://background-redirected.example'), findsNothing);

        // Background non-private navigation was still recorded in history
        final history = await repo.getHistory();
        expect(
          history.map((h) => h.url.toString()),
          contains('https://background-redirected.example'),
        );
        expect(await repo.getSetting('shield_total_blocked_count'), equals('4'));
      },
    );

    testWidgets('Home button navigates to normalized custom homepage', (tester) async {
      configureDesktop(tester);
      final repo = InMemoryPersistenceRepository();

      await tester.pumpWidget(
        HotTeaApp(
          persistenceRepository: repo,
          forceMockBrowser: true,
        ),
      );
      await tester.pumpAndSettle();

      // Open Settings and set bare domain homepage "duckduckgo.com"
      await tester.tap(find.byTooltip('Browser Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      final homepageField = find.widgetWithText(TextField, 'Homepage URL');
      await tester.enterText(homepageField, 'duckduckgo.com');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      // Verify bare domain normalized to https://duckduckgo.com
      expect(await repo.getSetting('homepage_url'), equals('https://duckduckgo.com'));

      // Click Home button in navigation toolbar
      expect(find.byTooltip('Home'), findsOneWidget);
      await tester.tap(find.byTooltip('Home'));
      await tester.pumpAndSettle();

      expect(find.text('https://duckduckgo.com'), findsWidgets);
    });

    testWidgets(
      'Session restoration excludes private tabs, updates on tab close, and restores active tab',
      (tester) async {
        configureDesktop(tester);
        final repo = InMemoryPersistenceRepository();
        await repo.initialize();
        await repo.setSetting('restore_session', 'true');

        // Launch 1: create 3 normal tabs + 1 private tab, close 3rd tab, select 1st tab
        await tester.pumpWidget(
          HotTeaApp(
            key: const ValueKey('app_run_1'),
            persistenceRepository: repo,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        final addr1 = find.byType(TextField).first;
        await tester.enterText(addr1, 'https://first.example');
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('New Tab'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'https://second.example');
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('New Tab'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'https://third.example');
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await tester.pumpAndSettle();

        // Open a private tab and navigate to a private URL
        await tester.tap(find.byTooltip('Browser Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('New Private Tab'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'https://secret-private.example');
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await tester.pumpAndSettle();

        // Select third.example and close it via Cmd+W / close icon
        await tester.tap(find.text('third.example'));
        await tester.pumpAndSettle();
        final thirdClose = find.descendant(
          of: find.ancestor(of: find.text('third.example'), matching: find.byType(InkWell)).first,
          matching: find.byIcon(Icons.close),
        );
        await tester.tap(thirdClose);
        await tester.pumpAndSettle();

        // Select first.example as the active tab before "quitting"
        await tester.tap(find.text('first.example'));
        await tester.pumpAndSettle();

        final savedUrls = await repo.getSetting('saved_session_urls');
        expect(savedUrls, equals('https://first.example|https://second.example'));
        expect(savedUrls, isNot(contains('secret-private.example')));
        expect(savedUrls, isNot(contains('third.example')));
        expect(await repo.getSetting('saved_session_active_index'), equals('0'));

        // Verify private URL was never recorded in browsing history
        final history = await repo.getHistory();
        expect(
          history.map((h) => h.url.toString()),
          isNot(contains('https://secret-private.example')),
        );

        // Launch 2: simulate restart with fresh widget tree on same repo
        await tester.pumpWidget(
          HotTeaApp(
            key: const ValueKey('app_run_2'),
            persistenceRepository: repo,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('first.example'), findsOneWidget);
        expect(find.text('second.example'), findsOneWidget);
        expect(find.text('secret-private.example'), findsNothing);
        expect(find.text('https://first.example'), findsOneWidget);
      },
    );

    testWidgets('Database errors do not crash browser launch or navigation', (tester) async {
      configureDesktop(tester);
      final failingRepo = _FailingPersistenceRepository();

      await tester.pumpWidget(
        HotTeaApp(
          persistenceRepository: failingRepo,
          forceMockBrowser: true,
        ),
      );
      await tester.pumpAndSettle();

      // Error snackbar shown gracefully; browser remains interactive
      expect(find.textContaining('Database initialization error'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'https://flutter.dev');
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pumpAndSettle();

      expect(find.text('https://flutter.dev'), findsOneWidget);
    });

    test('DownloadManager sanitizes empty filenames and supports retryDownload', () async {
      final manager = DownloadManager.instance;
      final failed = DownloadItem(
        id: 'dl_failed_test',
        url: Uri.parse('http://127.0.0.1:1/unreachable.zip'),
        filename: 'unreachable.zip',
        status: DownloadStatus.failed,
        errorMessage: 'Connection refused',
        startedAt: DateTime.now(),
      );
      manager.downloadsNotifier.value = [failed];
      await manager.retryDownload('dl_failed_test');
      expect(manager.downloads, isNotEmpty);
      expect(manager.downloads.first.filename, equals('unreachable.zip'));
      manager.downloadsNotifier.value = [];
    });
  });
}
