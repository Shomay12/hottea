import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hottea/core/persistence/in_memory_persistence_repository.dart';
import 'package:hottea/main.dart';

void main() {
  group('HotTea Mobile / iPhone UI Tests', () {
    testWidgets(
      'Renders compact mobile layout on iPhone screen dimensions (390x844)',
      (WidgetTester tester) async {
        final repo = InMemoryPersistenceRepository();
        tester.view.physicalSize = const Size(390 * 3, 844 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: repo,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        // Desktop brand chip is not rendered on mobile
        expect(find.text('HotTea'), findsNothing);

        // Minimal bottom navigation toolbar has essential actions only
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.byTooltip('Forward'), findsOneWidget);
        expect(find.byTooltip('New Tab'), findsOneWidget);
        expect(find.byTooltip('More Actions'), findsOneWidget);

        // Tab counter badge shows "1"
        expect(find.text('1'), findsOneWidget);

        // Tap tab switcher to open overview
        await tester.tap(find.text('1'));
        await tester.pumpAndSettle();

        expect(find.text('Tabs (1)'), findsOneWidget);
        expect(find.text('Done'), findsWidgets);

        // Tap "New Tab" in tab overview
        await tester.tap(find.text('New Tab'));
        await tester.pumpAndSettle();

        // Should have 2 tabs and return to browser
        expect(find.text('2'), findsOneWidget);

        // Tap More Actions to open menu sheet
        await tester.tap(find.byTooltip('More Actions'));
        await tester.pumpAndSettle();

        expect(find.text('Bookmarks'), findsOneWidget);
        expect(find.text('History'), findsOneWidget);
        expect(find.text('Downloads'), findsOneWidget);
        expect(find.text('Find in Page'), findsOneWidget);
        expect(find.text('Copy URL'), findsOneWidget);
        expect(find.text('Zoom'), findsOneWidget);
      },
    );

    testWidgets(
      'Mobile tab switcher distinguishes private tabs with shield',
      (WidgetTester tester) async {
        final repo = InMemoryPersistenceRepository();
        tester.view.physicalSize = const Size(390 * 3, 844 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: repo,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('1'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('New Private Tab'));
        await tester.pumpAndSettle();

        expect(find.text('2'), findsOneWidget);
        expect(find.byIcon(Icons.shield), findsAtLeastNWidgets(1));
      },
    );

    testWidgets(
      'Mobile menu opens Bookmarks and History and returns cleanly to browser',
      (WidgetTester tester) async {
        final repo = InMemoryPersistenceRepository();
        tester.view.physicalSize = const Size(390 * 3, 844 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: repo,
            forceMockBrowser: true,
            initialUrl: Uri.parse('https://flutter.dev'),
          ),
        );
        await tester.pumpAndSettle();

        // Open menu and navigate to Bookmarks
        await tester.tap(find.byTooltip('More Actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bookmarks'));
        await tester.pumpAndSettle();

        expect(find.text('No Bookmarks Saved'), findsOneWidget);
        await tester.tap(find.byTooltip('Return to Browser'));
        await tester.pumpAndSettle();

        // Open menu and navigate to History
        await tester.tap(find.byTooltip('More Actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();

        expect(find.text('Today'), findsOneWidget);
        await tester.tap(find.byTooltip('Return to Browser'));
        await tester.pumpAndSettle();

        expect(find.byTooltip('New Tab'), findsOneWidget);
      },
    );
  });
}
