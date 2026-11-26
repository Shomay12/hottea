import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hottea/core/persistence/in_memory_persistence_repository.dart';
import 'package:hottea/features/browser/domain/browser_engine.dart';
import 'package:hottea/features/browser/domain/browser_tab.dart';
import 'package:hottea/features/browser/presentation/widgets/browser_toolbar.dart';
import 'package:hottea/main.dart';

void main() {
  void configureDesktop(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280 * 2, 800 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());
  }

  group('HotTea Minimal Browser UI & Tab System Tests', () {
    testWidgets(
      'Renders minimal desktop browser chrome, unobstructed viewport, and clean browser menu',
      (WidgetTester tester) async {
        configureDesktop(tester);
        final repo = InMemoryPersistenceRepository();
        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: repo,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        // Row 1: Minimal brand mark and New Tab button
        expect(find.text('HotTea'), findsOneWidget);
        expect(find.byTooltip('New Tab'), findsOneWidget);

        // Row 2: Back, Forward, Reload, Address Bar, Bookmark, Browser Menu
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.byTooltip('Forward'), findsOneWidget);
        expect(find.byTooltip('Reload'), findsOneWidget);
        expect(find.byType(BrowserAddressBar), findsOneWidget);
        expect(find.text('Search or enter address'), findsWidgets);
        expect(find.byTooltip('Bookmark Page'), findsOneWidget);
        expect(find.byTooltip('Browser Menu'), findsOneWidget);

        // No AI branding or side panels obstructing main browser view
        expect(find.text('AI'), findsNothing);
        expect(find.text('AI Assistant'), findsNothing);
        expect(find.byTooltip('Close Panel'), findsNothing);

        // Open Browser Menu and verify standard browser actions
        await tester.tap(find.byTooltip('Browser Menu'));
        await tester.pumpAndSettle();

        expect(find.text('New Private Tab'), findsOneWidget);
        expect(find.text('Bookmarks'), findsOneWidget);
        expect(find.text('History'), findsOneWidget);
        expect(find.text('Downloads'), findsOneWidget);
        expect(find.text('Find in Page'), findsOneWidget);
        expect(find.text('Zoom'), findsOneWidget);
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('About HotTea'), findsOneWidget);
      },
    );

    testWidgets('Tab model: can create, switch, and close tabs', (WidgetTester tester) async {
      configureDesktop(tester);
      final repo = InMemoryPersistenceRepository();
      await tester.pumpWidget(
        HotTeaApp(
          persistenceRepository: repo,
          forceMockBrowser: true,
          initialUrl: Uri.parse('https://example.com'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('example.com'), findsOneWidget);

      // Tap "New Tab" button and verify switch to new tab
      await tester.tap(find.byTooltip('New Tab'));
      await tester.pumpAndSettle();
      expect(find.text('New Tab'), findsOneWidget);

      // Switch back to first tab by tapping its title
      await tester.tap(find.text('example.com'));
      await tester.pumpAndSettle();
      expect(find.text('https://example.com'), findsOneWidget);

      // Close a tab using the close icon
      expect(find.byIcon(Icons.close), findsWidgets);
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();
    });

    testWidgets(
      'Browser menu opens Bookmarks and chronological History lists cleanly',
      (WidgetTester tester) async {
        configureDesktop(tester);
        final repo = InMemoryPersistenceRepository();
        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: repo,
            forceMockBrowser: true,
            initialUrl: Uri.parse('https://example.com'),
          ),
        );
        await tester.pumpAndSettle();

        // Open Bookmarks from Browser Menu
        await tester.tap(find.byTooltip('Browser Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bookmarks'));
        await tester.pumpAndSettle();

        expect(find.text('No Bookmarks Saved'), findsOneWidget);

        // Toggle Bookmark on active page
        await tester.tap(find.byTooltip('Bookmark Page'));
        await tester.pumpAndSettle();

        // Should now list the bookmarked page and mark toolbar button active
        expect(find.text('No Bookmarks Saved'), findsNothing);
        expect(find.byIcon(Icons.bookmark), findsOneWidget);

        // Open History from Browser Menu and verify Today date separator
        await tester.tap(find.byTooltip('Browser Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();

        expect(find.text('Today'), findsOneWidget);
        expect(find.byType(ListView), findsWidgets);

        // Close panel to restore unobstructed viewport
        await tester.tap(find.byTooltip('Close Panel'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Close Panel'), findsNothing);
      },
    );

    testWidgets(
      'Closing the last remaining tab recreates a clean default tab',
      (WidgetTester tester) async {
        configureDesktop(tester);
        final repo = InMemoryPersistenceRepository();
        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: repo,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.close), findsWidgets);
        await tester.tap(find.byIcon(Icons.close).first);
        await tester.pumpAndSettle();

        expect(find.byType(TextField), findsWidgets);
        expect(find.byTooltip('New Tab'), findsOneWidget);
      },
    );

    testWidgets(
      'Browser menu opens Downloads list and About HotTea dialog',
      (WidgetTester tester) async {
        configureDesktop(tester);
        final repo = InMemoryPersistenceRepository();
        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: repo,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        // Open Downloads
        await tester.tap(find.byTooltip('Browser Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Downloads'));
        await tester.pumpAndSettle();
        expect(find.text('No Downloads'), findsOneWidget);

        // Open About HotTea
        await tester.tap(find.byTooltip('Browser Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('About HotTea'));
        await tester.pumpAndSettle();
        expect(find.text('HotTea Browser · Version 1.1'), findsOneWidget);

        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
      },
    );
  });

  group('BrowserTab & MockBrowserEngine Unit Tests', () {
    test('Navigation flow: loadUrl updates history and back/forward state', () async {
      final engine = MockBrowserEngine();
      final tab = BrowserTab(
        id: 'test_tab_1',
        engine: engine,
        initialUrl: Uri.parse('https://example.com'),
      );
      await engine.initialize(initialUrl: Uri.parse('https://example.com'));

      expect(tab.currentUrl, Uri.parse('https://example.com'));
      expect(tab.canGoBack, isFalse);
      expect(tab.canGoForward, isFalse);

      // Navigate to second page
      await tab.loadUrl(Uri.parse('https://flutter.dev'));
      expect(tab.currentUrl, Uri.parse('https://flutter.dev'));
      expect(tab.canGoBack, isTrue);
      expect(tab.canGoForward, isFalse);

      // Navigate backwards
      await tab.goBack();
      expect(tab.currentUrl, Uri.parse('https://example.com'));
      expect(tab.canGoBack, isFalse);
      expect(tab.canGoForward, isTrue);

      // Navigate forwards
      await tab.goForward();
      expect(tab.currentUrl, Uri.parse('https://flutter.dev'));
      expect(tab.canGoBack, isTrue);
      expect(tab.canGoForward, isFalse);

      await tab.dispose();
    });

    test('Error handling: Invalid protocol generates BrowserNavigationError', () async {
      final engine = MockBrowserEngine();
      final tab = BrowserTab(
        id: 'test_tab_2',
        engine: engine,
      );
      await engine.initialize();

      await tab.loadUrl(Uri.parse('ftp://invalid-server.com/resource'));

      expect(tab.error, isNotNull);
      expect(tab.error!.message, contains('Unsupported scheme'));

      tab.clearError();
      expect(tab.error, isNull);

      await tab.dispose();
    });
  });
}
