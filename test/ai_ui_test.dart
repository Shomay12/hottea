import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hottea/core/persistence/in_memory_persistence_repository.dart';
import 'package:hottea/features/ai/data/ai_gateway_impl.dart';
import 'package:hottea/features/browser/presentation/widgets/settings_and_shield_views.dart';
import 'package:hottea/main.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  InMemoryPersistenceRepository createRepoWithNote() {
    final repo = InMemoryPersistenceRepository();
    repo.createNote(
      title: 'Local First AI Architecture',
      content: 'Local inference ensures total offline privacy without remote leakage.',
      sourceUrl: Uri.parse('https://example.com/local-first'),
    );
    return repo;
  }

  void configureDesktop(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());
  }

  void configureMobile(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() => tester.view.resetPhysicalSize());
  }

  Future<void> scrollToAndTapOpenAi(WidgetTester tester) async {
    final settingsScrollable = find
        .descendant(
          of: find.byType(BrowserSettingsView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Open AI Assistant'),
      200,
      scrollable: settingsScrollable,
    );
    await tester.tap(find.text('Open AI Assistant'));
    await tester.pumpAndSettle();
  }

  Future<void> openDesktopAiFromSettings(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Browser Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await scrollToAndTapOpenAi(tester);
  }

  group('Optional AI Integration & Privacy Consent Tests', () {
    testWidgets(
      'AI Assistant is absent from primary navigation and accessible via Settings',
      (tester) async {
        configureDesktop(tester);
        final mockPersistence = createRepoWithNote();
        final mockGateway = AiGatewayImpl();

        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: mockPersistence,
            aiGateway: mockGateway,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        // Not displayed on main browser screen
        expect(find.text('AI Assistant'), findsNothing);

        await openDesktopAiFromSettings(tester);

        expect(find.text('AI Assistant'), findsOneWidget);
        expect(find.text('Hosted Cloud Execution Target'), findsOneWidget);
        expect(find.text('Inference Provider'), findsOneWidget);
        expect(find.text('Prompt'), findsOneWidget);
        expect(find.text('Send to AI'), findsOneWidget);
      },
    );

    testWidgets(
      'Local inference target shows Planned and fails explicitly without cloud fallback',
      (tester) async {
        configureDesktop(tester);
        final mockPersistence = createRepoWithNote();
        final mockGateway = AiGatewayImpl();

        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: mockPersistence,
            aiGateway: mockGateway,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        await openDesktopAiFromSettings(tester);

        final localChip = find.text('Local Runtime Engine (Planned)');
        expect(localChip, findsOneWidget);
        await tester.tap(localChip);
        await tester.pumpAndSettle();

        expect(find.text('Local On-Device Execution Target'), findsOneWidget);

        final promptField = find.widgetWithText(TextField, 'Enter prompt...');
        await tester.enterText(promptField, 'Test local privacy');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Send to AI'));
        await tester.pumpAndSettle();

        expect(find.text('AI Request Failed'), findsOneWidget);
        expect(
          find.textContaining('Local hardware inference runtime is not available'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Cloud request triggers Explicit Cloud Consent dialog and cancels without network call',
      (tester) async {
        configureDesktop(tester);
        final mockPersistence = createRepoWithNote();
        bool networkCalled = false;

        final mockClient = MockClient((request) async {
          networkCalled = true;
          return http.Response('{"choices":[{"message":{"content":"AI response text"}}]}', 200);
        });

        final mockGateway = AiGatewayImpl(client: mockClient);

        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: mockPersistence,
            aiGateway: mockGateway,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        await openDesktopAiFromSettings(tester);

        final promptField = find.widgetWithText(TextField, 'Enter prompt...');
        await tester.enterText(promptField, 'Query about privacy');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Send to AI'));
        await tester.pumpAndSettle();

        expect(find.text('Cloud Transmission Consent'), findsOneWidget);
        expect(find.textContaining('HotTea guarantees explicit consent'), findsOneWidget);
        expect(find.text('Authorize & Transmit'), findsOneWidget);

        await tester.tap(find.text('Cancel Request'));
        await tester.pumpAndSettle();

        expect(networkCalled, isFalse);
        expect(find.text('Request cancelled. No data transmitted.'), findsOneWidget);
      },
    );

    testWidgets(
      'Authorized cloud request sends context and displays formatted response with attribution',
      (tester) async {
        configureDesktop(tester);
        final mockPersistence = createRepoWithNote();

        final mockClient = MockClient((request) async {
          return http.Response(
            '{"choices":[{"message":{"content":"Synthesized local-first architecture details."}}],"usage":{"prompt_tokens":42,"completion_tokens":18,"total_tokens":60}}',
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final mockGateway = AiGatewayImpl(client: mockClient);
        mockGateway.updateProviderConfig(
          mockGateway.activeConfig.copyWith(apiKey: 'sk-test-key-12345'),
        );

        await tester.pumpWidget(
          HotTeaApp(
            persistenceRepository: mockPersistence,
            aiGateway: mockGateway,
            forceMockBrowser: true,
          ),
        );
        await tester.pumpAndSettle();

        await openDesktopAiFromSettings(tester);

        // Attach research note
        await tester.tap(find.text('Select Notes'));
        await tester.pumpAndSettle();

        expect(find.text('Select Research Notes for Context'), findsOneWidget);
        final checkbox = find.byType(CheckboxListTile).first;
        await tester.tap(checkbox);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Done (1 selected)'));
        await tester.pumpAndSettle();

        expect(find.text('Local First AI Architecture'), findsWidgets);

        final promptField = find.widgetWithText(TextField, 'Enter prompt...');
        await tester.enterText(promptField, 'Analyze the attached research note.');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Send to AI'));
        await tester.pumpAndSettle();

        expect(find.text('Cloud Transmission Consent'), findsOneWidget);
        expect(find.textContaining('Attached Research Context (1 passages)'), findsOneWidget);

        await tester.tap(find.text('Authorize & Transmit'));
        await tester.pumpAndSettle();

        expect(find.text('Synthesized local-first architecture details.'), findsOneWidget);
        expect(find.text('Tokens: prompt 42, completion 18, total 60'), findsOneWidget);
        expect(find.text('Supplied Evidence Context (Not model-invented):'), findsOneWidget);
        expect(find.text('Clip to Notes'), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget);
      },
    );

    testWidgets('Mobile Settings opens optional AI Assistant', (tester) async {
      configureMobile(tester);
      final mockPersistence = createRepoWithNote();
      final mockGateway = AiGatewayImpl();

      await tester.pumpWidget(
        HotTeaApp(
          persistenceRepository: mockPersistence,
          aiGateway: mockGateway,
          forceMockBrowser: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('More Actions'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Settings'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      await scrollToAndTapOpenAi(tester);

      expect(find.text('AI Assistant'), findsOneWidget);
      expect(find.text('Hosted Cloud Execution Target'), findsOneWidget);
    });
  });
}
