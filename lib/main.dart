import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/config/app_privacy_policy.dart';
import 'core/persistence/local_persistence_repository.dart';
import 'core/persistence/sqlite_persistence_repository.dart';
import 'core/theme/glass_components.dart';
import 'core/theme/glass_theme.dart';
import 'core/utils/external_launcher.dart';
import 'features/ai/data/ai_gateway_impl.dart';
import 'features/ai/domain/ai_gateway.dart';
import 'features/browser/data/browser_engine_factory.dart';
import 'features/browser/data/download_manager.dart';
import 'features/browser/domain/address_bar_parser.dart';
import 'features/browser/domain/browser_engine.dart';
import 'features/browser/domain/browser_tab.dart';
import 'features/browser/domain/download_item.dart';
import 'features/browser/domain/hottea_shield_rules.dart';
import 'features/browser/domain/search_engine.dart';
import 'features/browser/presentation/widgets/browser_collections_views.dart';
import 'features/browser/presentation/widgets/browser_tab_bar.dart';
import 'features/browser/presentation/widgets/browser_toolbar.dart';
import 'features/browser/presentation/widgets/mobile_tab_overview.dart';
import 'features/browser/presentation/widgets/new_tab_view.dart';
import 'features/browser/presentation/widgets/settings_and_shield_views.dart';
import 'features/research/data/webpage_extraction_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HotTeaApp());
}

final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.light);

class HotTeaApp extends StatelessWidget {
  final LocalPersistenceRepository? persistenceRepository;
  final bool forceMockBrowser;
  final AiGateway? aiGateway;
  final ThemeMode? initialThemeMode;
  final Uri? initialUrl;

  const HotTeaApp({
    super.key,
    this.persistenceRepository,
    this.forceMockBrowser = false,
    this.aiGateway,
    this.initialThemeMode,
    this.initialUrl,
  });

  @override
  Widget build(BuildContext context) {
    if (initialThemeMode != null) {
      themeModeNotifier.value = initialThemeMode!;
    }
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, currentThemeMode, _) {
        return MaterialApp(
          title: HotTeaPrivacyPolicy.appName,
          debugShowCheckedModeBanner: false,
          themeMode: currentThemeMode,
          theme: GlassTheme.buildLightTheme(),
          darkTheme: GlassTheme.buildDarkTheme(),
          home: HotTeaWorkspaceScreen(
            persistenceRepository: persistenceRepository,
            forceMockBrowser: forceMockBrowser,
            aiGateway: aiGateway,
            initialUrl: initialUrl,
          ),
        );
      },
    );
  }
}

class HotTeaWorkspaceScreen extends StatefulWidget {
  final bool forceMockBrowser;
  final LocalPersistenceRepository? persistenceRepository;
  final AiGateway? aiGateway;
  final Uri? initialUrl;

  const HotTeaWorkspaceScreen({
    super.key,
    this.forceMockBrowser = false,
    this.persistenceRepository,
    this.aiGateway,
    this.initialUrl,
  });

  @override
  State<HotTeaWorkspaceScreen> createState() => _HotTeaWorkspaceScreenState();
}

class _HotTeaWorkspaceScreenState extends State<HotTeaWorkspaceScreen>
    with WidgetsBindingObserver {
  late final LocalPersistenceRepository _persistenceRepo;
  bool _isRepoInitialized = false;

  final List<BrowserTab> _tabs = [];
  int _activeTabIndex = 0;

  final TextEditingController _urlController = TextEditingController();
  final FocusNode _urlFocusNode = FocusNode();
  final TextEditingController _hubSearchController = TextEditingController();

  // Find in page state
  bool _isFindInPageVisible = false;
  final TextEditingController _findController = TextEditingController();
  final FocusNode _findFocusNode = FocusNode();

  // Mobile navigation & tab overview state
  bool _isMobileTabSwitcherOpen = false;
  // null = Browser viewport; otherwise 'bookmarks', 'history', 'downloads', 'notes', 'settings', 'ai'
  String? _mobileActiveSection;

  // Desktop secondary panel state (closed by default so web viewport is 100% unobstructed)
  String? _desktopActivePanel;

  // Search Engine State
  SearchEngine _selectedSearchEngine = SearchEngineRegistry.defaultEngine;

  // Bookmarks State & Filter
  List<BookmarkEntity> _bookmarks = [];
  bool _isCurrentUrlBookmarked = false;
  final TextEditingController _bookmarksFilterController = TextEditingController();
  String _bookmarksFilterQuery = '';

  // History State & Filter
  List<HistoryEntry> _history = [];
  final TextEditingController _historyFilterController = TextEditingController();
  String _historyFilterQuery = '';

  // Notes & Optional Research State
  List<ResearchNote> _notes = [];
  ResearchNote? _selectedNote;
  final TextEditingController _noteTitleController = TextEditingController();
  final TextEditingController _noteContentController = TextEditingController();
  final WebpageExtractionService _extractionService = WebpageExtractionService();
  List<SourceEntity> _sources = [];
  List<EvidenceEntity> _evidenceList = [];
  String _activeResearchSubTab = 'evidence';
  final TextEditingController _evidenceFilterController = TextEditingController();
  String _evidenceFilterQuery = '';
  String? _selectedEvidenceTopic;
  final Set<int> _selectedEvidenceIdsForAi = {};
  bool _isExtractingPage = false;

  // Preferences & Session Restoration
  bool _restoreSessionEnabled = false;
  String _homepageUrl = 'about:blank';
  final TextEditingController _homepageController = TextEditingController(text: 'about:blank');
  ThemeMode _currentThemeMode = ThemeMode.light;

  // HotTea Shield State
  HotTeaShieldConfig _shieldConfig = const HotTeaShieldConfig();
  int _totalBlockedTrackers = 0;
  final Map<String, StreamSubscription<int>> _tabBlockedSubs = {};
  final Map<String, int> _tabLastBlockedCounts = {};
  final Map<String, String> _tabLastRecordedVisitKey = {};
  String? _lastSavedSessionSnapshot;

  // Optional AI Gateway State
  late final AiGateway _aiGateway;
  final TextEditingController _aiPromptController = TextEditingController();
  final TextEditingController _aiBaseUrlController = TextEditingController();
  final TextEditingController _aiModelController = TextEditingController();
  final TextEditingController _aiApiKeyController = TextEditingController();
  bool _isAiExecuting = false;
  AiResponse? _lastAiResponse;
  String? _aiError;
  final Set<int> _selectedNoteIdsForAi = {};
  bool _isAiApiKeyObscured = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _persistenceRepo = widget.persistenceRepository ?? SqlitePersistenceRepository();
    _aiGateway = widget.aiGateway ?? AiGatewayImpl();
    _initPersistenceAndLoad();
    _createNewTab(widget.initialUrl ?? _safeParseHomepageUri());
  }

  Uri _safeParseHomepageUri() {
    final trimmed = _homepageUrl.trim();
    if (trimmed.isEmpty || trimmed == 'about:blank') {
      return Uri.parse('about:blank');
    }
    final parsed = Uri.tryParse(trimmed);
    if (parsed != null &&
        ((parsed.scheme == 'http' || parsed.scheme == 'https') && parsed.host.isNotEmpty)) {
      return parsed;
    }
    return Uri.parse('about:blank');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _saveSession();
    }
  }

  Future<void> _initPersistenceAndLoad() async {
    try {
      await _persistenceRepo.initialize();
      if (!mounted) return;

      setState(() {
        _isRepoInitialized = true;
      });

      if (_tabs.isNotEmpty) {
        _recordHistoryIfCompleted(_activeTab);
      }
      await _refreshBookmarks();
      await _refreshHistory();
      await _refreshNotes();
      await _refreshSources();
      await _refreshEvidence();
      await _loadSearchEngineSetting();
      await _loadHomepageSetting();
      await _loadThemeSetting();
      await _loadShieldSettings();
      final restoredSession = await _loadSessionRestoreSetting();
      if (!restoredSession &&
          mounted &&
          widget.initialUrl == null &&
          _homepageUrl != 'about:blank' &&
          _tabs.length == 1 &&
          (_tabs.first.currentUrl == null || _tabs.first.currentUrl.toString() == 'about:blank')) {
        _loadUrlInActiveTab(_safeParseHomepageUri());
      }
      await _loadAiSettings();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Database initialization error: $e')),
        );
      }
    }
  }

  Future<void> _loadHomepageSetting() async {
    if (!_isRepoInitialized) return;
    try {
      final saved = await _persistenceRepo.getSetting('homepage_url');
      if (saved != null && saved.trim().isNotEmpty && mounted) {
        setState(() {
          _homepageUrl = saved.trim();
          _homepageController.text = _homepageUrl;
        });
      }
    } catch (_) {}
  }

  Future<void> _updateHomepage(String newUrl) async {
    final trimmed = newUrl.trim();
    if (trimmed.isEmpty) return;

    String normalized;
    if (trimmed == 'about:blank') {
      normalized = 'about:blank';
    } else {
      final parsed = AddressBarParser.parse(
        trimmed,
        engine: _selectedSearchEngine,
        cleanUrls: false,
        deAmpEnabled: false,
      );
      if (parsed.type == AddressBarInputType.directNavigation && parsed.targetUri != null) {
        normalized = parsed.targetUri.toString();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Please enter a valid homepage URL (e.g. https://duckduckgo.com or about:blank).',
              ),
            ),
          );
        }
        return;
      }
    }

    setState(() {
      _homepageUrl = normalized;
      _homepageController.text = normalized;
    });
    if (_isRepoInitialized) {
      try {
        await _persistenceRepo.setSetting('homepage_url', normalized);
      } catch (_) {}
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Homepage updated to $normalized'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _navigateToHome() {
    _loadUrlInActiveTab(_safeParseHomepageUri());
  }

  Future<void> _loadThemeSetting() async {
    if (!_isRepoInitialized) return;
    try {
      final saved = await _persistenceRepo.getSetting('theme_mode');
      if (saved != null) {
        final mode = switch (saved.toLowerCase()) {
          'dark' => ThemeMode.dark,
          'system' => ThemeMode.system,
          _ => ThemeMode.light,
        };
        if (mounted) {
          setState(() {
            _currentThemeMode = mode;
            themeModeNotifier.value = mode;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _updateThemeMode(ThemeMode mode) async {
    setState(() {
      _currentThemeMode = mode;
      themeModeNotifier.value = mode;
    });
    if (_isRepoInitialized) {
      try {
        await _persistenceRepo.setSetting('theme_mode', mode.name);
      } catch (_) {}
    }
  }

  Future<void> _loadAiSettings() async {
    if (!_isRepoInitialized) return;
    try {
      final savedProvider = await _persistenceRepo.getSetting('ai_provider_id');
      final savedBaseUrl = await _persistenceRepo.getSetting('ai_base_url');
      final savedModel = await _persistenceRepo.getSetting('ai_model');
      final savedApiKey = await _persistenceRepo.getSetting('ai_api_key');

      if (savedProvider != null && savedProvider.isNotEmpty) {
        _aiGateway.setActiveProvider(savedProvider);
      }
      final current = _aiGateway.activeConfig;
      _aiGateway.updateProviderConfig(
        current.copyWith(
          baseUrl: (savedBaseUrl != null && savedBaseUrl.isNotEmpty)
              ? savedBaseUrl
              : current.baseUrl,
          model: (savedModel != null && savedModel.isNotEmpty) ? savedModel : current.model,
          apiKey: (savedApiKey != null && savedApiKey.isNotEmpty) ? savedApiKey : current.apiKey,
        ),
      );

      if (mounted) {
        setState(() {
          _aiBaseUrlController.text = _aiGateway.activeConfig.baseUrl;
          _aiModelController.text = _aiGateway.activeConfig.model;
          _aiApiKeyController.text = _aiGateway.activeConfig.apiKey;
        });
      }
    } catch (_) {}
  }

  Future<bool> _loadSessionRestoreSetting() async {
    if (!_isRepoInitialized) return false;
    try {
      final restoreVal = await _persistenceRepo.getSetting('restore_session');
      final isEnabled = restoreVal == 'true';
      if (mounted) {
        setState(() => _restoreSessionEnabled = isEnabled);
      }

      if (isEnabled && widget.initialUrl == null) {
        final savedUrls = await _persistenceRepo.getSetting('saved_session_urls');
        final savedActiveIdxStr = await _persistenceRepo.getSetting('saved_session_active_index');
        if (savedUrls != null && savedUrls.isNotEmpty && mounted) {
          final rawItems = savedUrls.contains('\n') ? savedUrls.split('\n') : savedUrls.split('|');
          final urls = rawItems
              .map((s) => Uri.tryParse(s.trim()))
              .whereType<Uri>()
              .where((u) => u.scheme == 'http' || u.scheme == 'https')
              .toList();

          if (urls.isNotEmpty) {
            for (final t in _tabs) {
              _cleanupTabTracking(t.id);
              t.dispose();
            }
            setState(() => _tabs.clear());
            for (final u in urls) {
              _createNewTab(u);
            }
            final savedActiveIdx = int.tryParse(savedActiveIdxStr ?? '');
            if (savedActiveIdx != null && savedActiveIdx >= 0 && savedActiveIdx < _tabs.length) {
              _selectTab(savedActiveIdx);
            }
            return true;
          }
        }
      }
    } catch (_) {}
    return false;
  }

  Future<void> _saveSession({bool force = false}) async {
    if (!_isRepoInitialized || !_restoreSessionEnabled) return;
    try {
      final validUrls = <String>[];
      int persistedActiveIdx = 0;
      for (int i = 0; i < _tabs.length; i++) {
        final t = _tabs[i];
        if (!t.isPrivate && t.currentUrl != null && t.currentUrl!.scheme != 'about') {
          if (i == _activeTabIndex) {
            persistedActiveIdx = validUrls.length;
          }
          validUrls.add(t.currentUrl!.toString());
        }
      }
      final joined = validUrls.join('|');
      final snapshot = '$joined#$persistedActiveIdx';
      if (!force && _lastSavedSessionSnapshot == snapshot) return;
      _lastSavedSessionSnapshot = snapshot;
      await _persistenceRepo.setSetting('saved_session_urls', joined);
      await _persistenceRepo.setSetting(
        'saved_session_active_index',
        persistedActiveIdx.toString(),
      );
    } catch (_) {}
  }

  Future<void> _toggleRestoreSession(bool enabled) async {
    setState(() => _restoreSessionEnabled = enabled);
    if (_isRepoInitialized) {
      try {
        await _persistenceRepo.setSetting('restore_session', enabled ? 'true' : 'false');
        if (enabled) {
          await _saveSession(force: true);
        } else {
          _lastSavedSessionSnapshot = null;
          await _persistenceRepo.setSetting('saved_session_urls', '');
          await _persistenceRepo.setSetting('saved_session_active_index', '0');
        }
      } catch (_) {}
    }
  }

  Future<void> _loadShieldSettings() async {
    if (!_isRepoInitialized) return;
    try {
      final shieldEnabledStr = await _persistenceRepo.getSetting('shield_enabled');
      final blockAdsStr = await _persistenceRepo.getSetting('block_ads_trackers');
      final blockCookiesStr = await _persistenceRepo.getSetting('block_third_party_cookies');
      final sameTabStr = await _persistenceRepo.getSetting('same_tab_redirection');
      final defuseAntiAdblockStr = await _persistenceRepo.getSetting('defuse_anti_adblock');
      final autoDismissWallsStr = await _persistenceRepo.getSetting('auto_dismiss_cookie_walls');
      final cleanUrlsStr = await _persistenceRepo.getSetting('clean_urls');
      final deAmpStr = await _persistenceRepo.getSetting('deamp_enabled');
      final farblingStr = await _persistenceRepo.getSetting('block_fingerprinting');
      final scriptsStr = await _persistenceRepo.getSetting('block_scripts');
      final aggressiveStr = await _persistenceRepo.getSetting('aggressive_ad_blocking');
      final disabledDomainsStr = await _persistenceRepo.getSetting('disabled_domains') ?? '';
      final totalBlockedStr = await _persistenceRepo.getSetting('shield_total_blocked_count');

      final disabled = disabledDomainsStr.isEmpty
          ? <String>{}
          : disabledDomainsStr
              .split(',')
              .map((e) => e.trim().toLowerCase())
              .where((e) => e.isNotEmpty)
              .toSet();

      final loaded = HotTeaShieldConfig(
        shieldEnabled: shieldEnabledStr != 'false',
        blockAdsAndTrackers: blockAdsStr != 'false',
        blockThirdPartyCookies: blockCookiesStr != 'false',
        keepNavigationsInSameTab: sameTabStr != 'false',
        defuseAntiAdblockAndGates: defuseAntiAdblockStr != 'false',
        autoDismissCookieWalls: autoDismissWallsStr != 'false',
        cleanUrls: cleanUrlsStr != 'false',
        deAmpEnabled: deAmpStr != 'false',
        blockFingerprinting: farblingStr != 'false',
        blockScripts: scriptsStr == 'true',
        aggressiveAdBlocking: aggressiveStr == 'true',
        disabledDomains: disabled,
      );

      final totalBlocked = int.tryParse(totalBlockedStr ?? '0') ?? 0;

      if (mounted) {
        setState(() {
          _shieldConfig = loaded;
          _totalBlockedTrackers = totalBlocked;
        });
        for (final tab in _tabs) {
          tab.updateShieldConfig(loaded);
        }
      }
    } catch (_) {}
  }

  Future<void> _updateShieldConfig(HotTeaShieldConfig newConfig) async {
    setState(() => _shieldConfig = newConfig);
    for (final tab in _tabs) {
      tab.updateShieldConfig(newConfig);
    }
    if (!_isRepoInitialized) return;
    try {
      for (final entry in newConfig.toPersistenceMap().entries) {
        await _persistenceRepo.setSetting(entry.key, entry.value);
      }
    } catch (_) {}
  }

  Future<void> _refreshBookmarks() async {
    if (!_isRepoInitialized) return;
    try {
      final items = await _persistenceRepo.getBookmarks();
      if (mounted) {
        setState(() => _bookmarks = items);
        _checkCurrentUrlBookmarked();
      }
    } catch (_) {}
  }

  Future<void> _refreshHistory() async {
    if (!_isRepoInitialized) return;
    try {
      final items = await _persistenceRepo.getHistory();
      if (mounted) {
        setState(() => _history = items);
      }
    } catch (_) {}
  }

  Future<void> _refreshNotes() async {
    if (!_isRepoInitialized) return;
    try {
      final items = await _persistenceRepo.getNotes();
      if (mounted) {
        setState(() {
          _notes = items;
          if (_selectedNote == null && items.isNotEmpty) {
            _selectNote(items.first);
          } else if (items.isEmpty) {
            _selectedNote = null;
            _noteTitleController.clear();
            _noteContentController.clear();
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshSources() async {
    if (!_isRepoInitialized) return;
    try {
      final items = await _persistenceRepo.getSources();
      if (mounted) {
        setState(() => _sources = items);
      }
    } catch (_) {}
  }

  Future<void> _refreshEvidence() async {
    if (!_isRepoInitialized) return;
    try {
      final items = await _persistenceRepo.getEvidence(
        topic: _selectedEvidenceTopic,
        query: _evidenceFilterQuery.isNotEmpty ? _evidenceFilterQuery : null,
      );
      if (mounted) {
        setState(() => _evidenceList = items);
      }
    } catch (_) {}
  }

  Future<void> _loadSearchEngineSetting() async {
    if (!_isRepoInitialized) return;
    try {
      final savedId = await _persistenceRepo.getSetting('selected_search_engine');
      if (savedId != null && mounted) {
        setState(() {
          _selectedSearchEngine = SearchEngineRegistry.getById(savedId);
        });
      }
    } catch (_) {}
  }

  Future<void> _selectSearchEngine(SearchEngine engine) async {
    setState(() => _selectedSearchEngine = engine);
    if (_isRepoInitialized) {
      try {
        await _persistenceRepo.setSetting('selected_search_engine', engine.id);
      } catch (_) {}
    }
  }

  void _selectNote(ResearchNote note) {
    setState(() {
      _selectedNote = note;
      _noteTitleController.text = note.title;
      _noteContentController.text = note.content;
    });
  }

  void _checkCurrentUrlBookmarked() {
    final current = _tabs.isNotEmpty ? _activeTab.currentUrl : null;
    if (current == null) {
      if (_isCurrentUrlBookmarked && mounted) {
        setState(() => _isCurrentUrlBookmarked = false);
      }
      return;
    }
    final cleanCurrent = current.toString();
    final bookmarked = _bookmarks.any((b) => b.url.toString() == cleanCurrent);
    if (_isCurrentUrlBookmarked != bookmarked && mounted) {
      setState(() => _isCurrentUrlBookmarked = bookmarked);
    }
  }

  void _cleanupTabTracking(String tabId) {
    _tabBlockedSubs.remove(tabId)?.cancel();
    _tabLastBlockedCounts.remove(tabId);
    _tabLastRecordedVisitKey.remove(tabId);
  }

  void _onTabStateChanged(BrowserTab tab) {
    if (!mounted || !_tabs.contains(tab)) return;
    final isActive = _tabs.isNotEmpty && identical(tab, _activeTab);

    setState(() {
      if (isActive && !_urlFocusNode.hasFocus && tab.currentUrl != null) {
        final urlStr = tab.currentUrl.toString();
        _urlController.text = urlStr == 'about:blank' ? '' : urlStr;
      }
    });

    if (isActive) {
      _checkCurrentUrlBookmarked();
    }
    _recordHistoryIfCompleted(tab);
    _saveSession();
  }

  void _createNewTab([Uri? initialUrl, bool isPrivate = false]) {
    final newUrl =
        initialUrl ?? (isPrivate ? Uri.parse('about:blank') : _safeParseHomepageUri());
    final engine = BrowserEngineFactory.createEngine(
      initialUrl: newUrl,
      forceMock: widget.forceMockBrowser,
      isPrivate: isPrivate,
      shieldConfig: _shieldConfig,
    );

    final tabId = 'tab_${DateTime.now().microsecondsSinceEpoch}_${_tabs.length}';
    late final BrowserTab tab;
    tab = BrowserTab(
      id: tabId,
      engine: engine,
      initialUrl: newUrl,
      onStateChanged: () => _onTabStateChanged(tab),
    );

    _tabLastBlockedCounts[tabId] = 0;
    _tabBlockedSubs[tabId] = tab.blockedCountStream.listen((count) {
      if (!mounted) return;
      final prev = _tabLastBlockedCounts[tabId] ?? 0;
      _tabLastBlockedCounts[tabId] = count;
      if (count > prev) {
        final delta = count - prev;
        setState(() => _totalBlockedTrackers += delta);
        if (_isRepoInitialized) {
          _persistenceRepo
              .setSetting('shield_total_blocked_count', _totalBlockedTrackers.toString())
              .catchError((_) {});
        }
      }
    });

    setState(() {
      _tabs.add(tab);
      _activeTabIndex = _tabs.length - 1;
      _isMobileTabSwitcherOpen = false;
      _mobileActiveSection = null;
      _urlController.text = newUrl.toString() == 'about:blank' ? '' : newUrl.toString();
    });
    _urlFocusNode.unfocus();
    _checkCurrentUrlBookmarked();
    _recordHistoryIfCompleted(tab);
    _saveSession();
  }

  void _selectTab(int index) {
    if (index < 0 || index >= _tabs.length) return;
    _urlFocusNode.unfocus();
    setState(() {
      _activeTabIndex = index;
      _isMobileTabSwitcherOpen = false;
      final cur = _tabs[index].currentUrl?.toString() ?? '';
      _urlController.text = cur == 'about:blank' ? '' : cur;
    });
    _checkCurrentUrlBookmarked();
    _saveSession();
  }

  void _loadUrlInActiveTab(Uri url) {
    if (_tabs.isEmpty) return;
    _urlFocusNode.unfocus();
    final urlStr = url.toString();
    setState(() {
      _urlController.text = urlStr == 'about:blank' ? '' : urlStr;
      _isMobileTabSwitcherOpen = false;
      _mobileActiveSection = null;
    });
    _activeTab.loadUrl(url);
  }

  void _recordHistoryIfCompleted(BrowserTab tab) {
    if (!_isRepoInitialized || !_tabs.contains(tab)) return;
    if (tab.isPrivate || tab.error != null || tab.isLoading) return;
    final url = tab.currentUrl;
    if (url == null || url.scheme == 'about') return;

    final resolvedTitle = tab.currentTitle.isEmpty
        ? (url.host.isNotEmpty ? url.host : url.toString())
        : tab.currentTitle;
    final visitKey = '$url|$resolvedTitle';
    if (_tabLastRecordedVisitKey[tab.id] == visitKey) return;
    _tabLastRecordedVisitKey[tab.id] = visitKey;

    _persistenceRepo
        .recordVisit(url: url, title: resolvedTitle)
        .then((_) => _refreshHistory())
        .catchError((_) {});
  }

  void _closeTab(int index) {
    if (index < 0 || index >= _tabs.length) return;
    final tabToClose = _tabs[index];
    _cleanupTabTracking(tabToClose.id);

    if (_tabs.length <= 1) {
      setState(() => _tabs.clear());
      tabToClose.dispose();
      _createNewTab(_safeParseHomepageUri());
      _saveSession(force: true);
      return;
    }

    setState(() {
      _tabs.removeAt(index);
      if (index < _activeTabIndex) {
        _activeTabIndex -= 1;
      } else if (_activeTabIndex >= _tabs.length) {
        _activeTabIndex = _tabs.length - 1;
      }
      final cur = _tabs[_activeTabIndex].currentUrl?.toString() ?? '';
      _urlController.text = cur == 'about:blank' ? '' : cur;
    });
    tabToClose.dispose();
    _checkCurrentUrlBookmarked();
    _saveSession(force: true);
  }

  BrowserTab get _activeTab => _tabs[_activeTabIndex];

  void _focusAddressBar() {
    _urlFocusNode.requestFocus();
    _urlController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _urlController.text.length,
    );
  }

  void _copyCurrentUrl() {
    final url = _activeTab.currentUrl?.toString();
    if (url != null && url.isNotEmpty && url != 'about:blank') {
      Clipboard.setData(ClipboardData(text: url));
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('URL copied to clipboard.'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    }
  }

  void _toggleFindInPage() {
    setState(() => _isFindInPageVisible = !_isFindInPageVisible);
    if (_isFindInPageVisible) {
      _findFocusNode.requestFocus();
      if (_findController.text.isNotEmpty) {
        _activeTab.findInPage(_findController.text, forward: true);
      }
    } else {
      _activeTab.clearFindInPage();
    }
  }

  void _closeFindInPage() {
    setState(() => _isFindInPageVisible = false);
    _findController.clear();
    _activeTab.clearFindInPage();
  }

  void _openSection(String sectionKey, {required bool isMobile}) {
    setState(() {
      if (isMobile) {
        _mobileActiveSection = sectionKey;
      } else {
        _desktopActivePanel = (_desktopActivePanel == sectionKey) ? null : sectionKey;
      }
    });
  }

  void _handleDesktopMenuAction(BrowserMenuAction action) {
    switch (action) {
      case BrowserMenuAction.newTab:
        _createNewTab();
      case BrowserMenuAction.newPrivateTab:
        _createNewTab(null, true);
      case BrowserMenuAction.bookmarks:
        _openSection('bookmarks', isMobile: false);
      case BrowserMenuAction.history:
        _openSection('history', isMobile: false);
      case BrowserMenuAction.downloads:
        _openSection('downloads', isMobile: false);
      case BrowserMenuAction.findInPage:
        _toggleFindInPage();
      case BrowserMenuAction.researchNotes:
        _openSection('notes', isMobile: false);
      case BrowserMenuAction.settings:
        _openSection('settings', isMobile: false);
      case BrowserMenuAction.about:
        showAboutHotTeaDialog(context, onOpenPrivacy: _showPrivacyDisclosureDialog);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final sub in _tabBlockedSubs.values) {
      sub.cancel();
    }
    _tabBlockedSubs.clear();
    _tabLastBlockedCounts.clear();
    _tabLastRecordedVisitKey.clear();
    for (final tab in _tabs) {
      tab.dispose();
    }
    _urlFocusNode.dispose();
    _urlController.dispose();
    _hubSearchController.dispose();
    _homepageController.dispose();
    _findFocusNode.dispose();
    _findController.dispose();
    _bookmarksFilterController.dispose();
    _historyFilterController.dispose();
    _evidenceFilterController.dispose();
    _noteTitleController.dispose();
    _noteContentController.dispose();
    _aiPromptController.dispose();
    _aiBaseUrlController.dispose();
    _aiModelController.dispose();
    _aiApiKeyController.dispose();
    _persistenceRepo.close().catchError((_) {});
    super.dispose();
  }

  void _onNavigate([String? rawText]) {
    final text = (rawText ?? _urlController.text).trim();
    if (text.isEmpty) return;

    final parseResult = AddressBarParser.parse(
      text,
      engine: _selectedSearchEngine,
      cleanUrls: _shieldConfig.shieldEnabled && _shieldConfig.cleanUrls,
      deAmpEnabled: _shieldConfig.shieldEnabled && _shieldConfig.deAmpEnabled,
    );

    switch (parseResult.type) {
      case AddressBarInputType.empty:
        return;

      case AddressBarInputType.unsupportedScheme:
        final palette = GlassTheme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(parseResult.errorMessage ?? 'Unsupported URL scheme.'),
            backgroundColor: palette.danger,
          ),
        );
        return;

      case AddressBarInputType.directNavigation:
      case AddressBarInputType.search:
        final target = parseResult.targetUri;
        if (target != null) {
          _loadUrlInActiveTab(target);
        }
        return;
    }
  }

  Future<void> _toggleBookmark() async {
    final currentUrl = _activeTab.currentUrl;
    if (currentUrl == null || !_isRepoInitialized || currentUrl.scheme == 'about') return;

    try {
      if (_isCurrentUrlBookmarked) {
        final existing =
            _bookmarks.firstWhere((b) => b.url.toString() == currentUrl.toString());
        if (existing.id != null) {
          await _persistenceRepo.deleteBookmark(existing.id!);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bookmark removed.'),
              duration: Duration(seconds: 1),
            ),
          );
        }
      } else {
        await _persistenceRepo.addBookmark(
          url: currentUrl,
          title: _activeTab.currentTitle.isEmpty
              ? (currentUrl.host.isNotEmpty ? currentUrl.host : currentUrl.toString())
              : _activeTab.currentTitle,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Page bookmarked.'),
            duration: Duration(seconds: 1),
          ),
        );
      }
      await _refreshBookmarks();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bookmark error: $e')),
      );
    }
  }

  Future<void> _confirmAndClearHistory() async {
    final palette = GlassTheme.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Clear Browsing History?',
          style: TextStyle(fontSize: 16, color: palette.textPrimary),
        ),
        content: Text(
          'This removes all locally recorded history entries.',
          style: TextStyle(fontSize: 13, color: palette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: palette.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Clear All', style: TextStyle(color: palette.danger)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await _persistenceRepo.clearAllHistory();
        await _refreshHistory();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('All browsing history cleared.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to clear history: $e')),
          );
        }
      }
    }
  }

  Future<void> _clipActivePageToNotes({required bool isMobile}) async {
    final url = _activeTab.currentUrl;
    final title = _activeTab.currentTitle.isEmpty
        ? (url?.host ?? 'Web Resource')
        : _activeTab.currentTitle;
    final snippet =
        '# $title\n\n- Source: ${url?.toString() ?? "unknown"}\n- Clipped: ${DateTime.now().toLocal()}\n\n## Notes\n';

    try {
      final newNote = await _persistenceRepo.createNote(
        title: title,
        content: snippet,
        sourceUrl: url,
      );
      await _refreshNotes();
      _selectNote(newNote);
      if (!mounted) return;
      setState(() {
        _activeResearchSubTab = 'notes';
        if (isMobile) {
          _mobileActiveSection = 'notes';
        } else {
          _desktopActivePanel = 'notes';
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Clipped page to research notes.'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to clip note: $e')),
      );
    }
  }

  Future<void> _extractCurrentPageAndOpenClipModal() async {
    final currentUrl = _activeTab.currentUrl;
    if (currentUrl == null || (currentUrl.scheme == 'about' && currentUrl.path != 'blank')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please navigate to a webpage before clipping evidence.'),
        ),
      );
      return;
    }

    setState(() => _isExtractingPage = true);

    SourceEntity? sourceToUse;
    String? initialPassage;

    try {
      final result = await _extractionService.extractFromEngine(_activeTab.engine);
      if (result.isSuccess && result.source != null) {
        sourceToUse = await _persistenceRepo.saveSource(result.source!);
        await _refreshSources();
        initialPassage = result.activeSelection;
      } else {
        final fallbackSource = SourceEntity(
          url: currentUrl,
          title: _activeTab.currentTitle.isNotEmpty
              ? _activeTab.currentTitle
              : currentUrl.toString(),
          capturedAt: DateTime.now(),
        );
        sourceToUse = await _persistenceRepo.saveSource(fallbackSource);
        await _refreshSources();
      }
    } catch (_) {
      final fallbackSource = SourceEntity(
        url: currentUrl,
        title: _activeTab.currentTitle.isNotEmpty
            ? _activeTab.currentTitle
            : currentUrl.toString(),
        capturedAt: DateTime.now(),
      );
      sourceToUse = await _persistenceRepo.saveSource(fallbackSource);
      await _refreshSources();
    } finally {
      if (mounted) {
        setState(() => _isExtractingPage = false);
      }
    }

    if (mounted) {
      _showCaptureEvidenceModal(
        initialSource: sourceToUse,
        initialPassage: initialPassage,
      );
    }
  }

  void _showCaptureEvidenceModal({
    required SourceEntity initialSource,
    String? initialPassage,
  }) {
    final passageController = TextEditingController(text: initialPassage ?? '');
    final headingController = TextEditingController();
    final annotationController = TextEditingController();
    final tagsController = TextEditingController();
    final topicController = TextEditingController(text: _selectedEvidenceTopic ?? '');

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final palette = GlassTheme.of(ctx);
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              title: Text(
                'Capture Evidence Passage',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480, maxHeight: 520),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        initialSource.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        (initialSource.canonicalUrl ?? initialSource.url).toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: palette.textMuted),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: passageController,
                        maxLines: 4,
                        style: TextStyle(fontSize: 13, color: palette.textPrimary),
                        decoration: _modalInputDecoration(
                          palette,
                          hint: 'Paste or enter verbatim passage...',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: headingController,
                        style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                        decoration: _modalInputDecoration(
                          palette,
                          hint: 'Section / Heading (optional)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: annotationController,
                        maxLines: 2,
                        style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                        decoration: _modalInputDecoration(
                          palette,
                          hint: 'Annotation (optional)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: tagsController,
                              style: TextStyle(fontSize: 12, color: palette.textPrimary),
                              decoration: _modalInputDecoration(
                                palette,
                                hint: 'Tags (comma-separated)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: topicController,
                              style: TextStyle(fontSize: 12, color: palette.textPrimary),
                              decoration: _modalInputDecoration(palette, hint: 'Topic'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Cancel', style: TextStyle(color: palette.textSecondary)),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final passage = passageController.text.trim();
                    if (passage.isEmpty) return;

                    final tags = tagsController.text
                        .split(',')
                        .map((t) => t.trim())
                        .where((t) => t.isNotEmpty)
                        .toList();

                    final evidence = EvidenceEntity(
                      sourceId: initialSource.id,
                      sourceUrl: initialSource.canonicalUrl ?? initialSource.url,
                      sourceTitle: initialSource.title,
                      passage: passage,
                      contextHeading: headingController.text.trim().isNotEmpty
                          ? headingController.text.trim()
                          : null,
                      annotation: annotationController.text.trim().isNotEmpty
                          ? annotationController.text.trim()
                          : null,
                      tags: tags,
                      topic: topicController.text.trim().isNotEmpty
                          ? topicController.text.trim()
                          : null,
                      capturedAt: DateTime.now(),
                    );

                    await _persistenceRepo.saveEvidence(evidence);
                    await _refreshEvidence();
                    if (!mounted || !ctx.mounted) return;
                    Navigator.pop(ctx);

                    setState(() {
                      _activeResearchSubTab = 'evidence';
                      if (MediaQuery.sizeOf(context).width >= 600) {
                        _desktopActivePanel = 'notes';
                      } else {
                        _mobileActiveSection = 'notes';
                      }
                    });
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showEditEvidenceModal(EvidenceEntity evidence) {
    final annotationController = TextEditingController(text: evidence.annotation ?? '');
    final tagsController = TextEditingController(text: evidence.tags.join(', '));
    final topicController = TextEditingController(text: evidence.topic ?? '');
    final headingController = TextEditingController(text: evidence.contextHeading ?? '');

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final palette = GlassTheme.of(ctx);
        return AlertDialog(
          title: Text(
            'Edit Evidence',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: headingController,
                    style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                    decoration: _modalInputDecoration(palette, hint: 'Section / Heading'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: annotationController,
                    maxLines: 2,
                    style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                    decoration: _modalInputDecoration(palette, hint: 'Annotation'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: tagsController,
                    style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                    decoration: _modalInputDecoration(palette, hint: 'Tags'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: topicController,
                    style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                    decoration: _modalInputDecoration(palette, hint: 'Topic'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: palette.textSecondary)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final tags = tagsController.text
                    .split(',')
                    .map((t) => t.trim())
                    .where((t) => t.isNotEmpty)
                    .toList();
                final updated = evidence.copyWith(
                  contextHeading: headingController.text.trim().isNotEmpty
                      ? headingController.text.trim()
                      : null,
                  annotation: annotationController.text.trim().isNotEmpty
                      ? annotationController.text.trim()
                      : null,
                  tags: tags,
                  topic: topicController.text.trim().isNotEmpty
                      ? topicController.text.trim()
                      : null,
                );
                await _persistenceRepo.updateEvidence(updated);
                await _refreshEvidence();
                if (mounted && ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  void _showSourceDetailsModal(SourceEntity source) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final palette = GlassTheme.of(ctx);
        return AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Webpage Source Details',
                style: TextStyle(fontSize: 11.5, color: palette.textMuted),
              ),
              const SizedBox(height: 2),
              Text(
                source.title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 480),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () {
                      Navigator.pop(ctx);
                      _loadUrlInActiveTab(source.url);
                    },
                    child: Text(
                      source.url.toString(),
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.accent,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  if (source.author != null || source.publishedDate != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${source.author != null ? 'Author: ${source.author}  ' : ''}${source.publishedDate != null ? 'Published: ${source.publishedDate}' : ''}',
                      style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                    ),
                  ],
                  if (source.headings.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Headings',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...source.headings.map(
                      (h) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          h,
                          style: TextStyle(fontSize: 12, color: palette.textSecondary),
                        ),
                      ),
                    ),
                  ],
                  if (source.extractedText != null && source.extractedText!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Extracted Text',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      source.extractedText!,
                      maxLines: 8,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Close', style: TextStyle(color: palette.textSecondary)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _showCaptureEvidenceModal(initialSource: source);
              },
              child: const Text('Clip Passage'),
            ),
          ],
        );
      },
    );
  }

  InputDecoration _modalInputDecoration(BrowserPalette palette, {required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 12, color: palette.textMuted),
      filled: true,
      fillColor: palette.background,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: palette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: palette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: palette.accent),
      ),
    );
  }

  void _showPrivacyDisclosureDialog() {
    final palette = GlassTheme.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'HotTea Privacy Guarantees',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _privacyLine(palette, '1. Zero telemetry by default.'),
              _privacyLine(palette, '2. Local SQLite persistence; no cloud sync.'),
              _privacyLine(palette, '3. Automatic credential and token URL sanitization.'),
              _privacyLine(palette, '4. Private tabs write zero history or disk cookies.'),
              _privacyLine(palette, '5. Explicit user consent before any external AI request.'),
            ],
          ),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _privacyLine(BrowserPalette palette, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(fontSize: 12.5, color: palette.textSecondary, height: 1.35),
      ),
    );
  }

  void _showMobileMenuSheet(BuildContext context, BrowserTab activeTab) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final palette = GlassTheme.of(ctx);
        var localZoom = activeTab.zoomLevel;

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                border: Border(top: BorderSide(color: palette.border)),
              ),
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 34,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: palette.borderStrong,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.home_outlined,
                        label: 'Home',
                        onTap: () {
                          Navigator.pop(ctx);
                          _navigateToHome();
                        },
                      ),
                      _mobileMenuTile(
                        palette: palette,
                        icon: _isCurrentUrlBookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        label: _isCurrentUrlBookmarked ? 'Remove Bookmark' : 'Bookmark Page',
                        onTap: () {
                          Navigator.pop(ctx);
                          _toggleBookmark();
                        },
                      ),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.bookmarks_outlined,
                        label: 'Bookmarks',
                        onTap: () {
                          Navigator.pop(ctx);
                          _openSection('bookmarks', isMobile: true);
                        },
                      ),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.history_rounded,
                        label: 'History',
                        onTap: () {
                          Navigator.pop(ctx);
                          _openSection('history', isMobile: true);
                        },
                      ),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.download_outlined,
                        label: 'Downloads',
                        onTap: () {
                          Navigator.pop(ctx);
                          _openSection('downloads', isMobile: true);
                        },
                      ),
                      Divider(height: 8, color: palette.border),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.search_rounded,
                        label: 'Find in Page',
                        onTap: () {
                          Navigator.pop(ctx);
                          _toggleFindInPage();
                        },
                      ),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.copy_rounded,
                        label: 'Copy URL',
                        onTap: () {
                          _copyCurrentUrl();
                          Navigator.pop(ctx);
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        child: Row(
                          children: [
                            Icon(Icons.zoom_in_outlined, size: 19, color: palette.textSecondary),
                            const SizedBox(width: 14),
                            Text(
                              'Zoom',
                              style: TextStyle(fontSize: 14, color: palette.textPrimary),
                            ),
                            const Spacer(),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.remove_rounded, size: 17, color: palette.textPrimary),
                              onPressed: () {
                                activeTab.zoomOut();
                                setSheetState(() {
                                  localZoom = (localZoom * 0.8).clamp(0.25, 5.0);
                                });
                              },
                            ),
                            Text(
                              '${(localZoom * 100).round()}%',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: palette.textSecondary,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.add_rounded, size: 17, color: palette.textPrimary),
                              onPressed: () {
                                activeTab.zoomIn();
                                setSheetState(() {
                                  localZoom = (localZoom * 1.25).clamp(0.25, 5.0);
                                });
                              },
                            ),
                            TextButton(
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                              onPressed: () {
                                activeTab.resetZoom();
                                setSheetState(() => localZoom = 1.0);
                              },
                              child: Text(
                                'Reset',
                                style: TextStyle(fontSize: 12, color: palette.accent),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 8, color: palette.border),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.shield_outlined,
                        label: 'Site Protections',
                        onTap: () {
                          Navigator.pop(ctx);
                          showSiteShieldSheet(
                            context: context,
                            activeTab: activeTab,
                            shieldConfig: _shieldConfig,
                            onUpdateConfig: _updateShieldConfig,
                          );
                        },
                      ),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.note_add_outlined,
                        label: 'Clip to Notes',
                        onTap: () {
                          Navigator.pop(ctx);
                          _clipActivePageToNotes(isMobile: true);
                        },
                      ),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.note_outlined,
                        label: 'Research Notes',
                        onTap: () {
                          Navigator.pop(ctx);
                          _openSection('notes', isMobile: true);
                        },
                      ),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.settings_outlined,
                        label: 'Settings',
                        onTap: () {
                          Navigator.pop(ctx);
                          _openSection('settings', isMobile: true);
                        },
                      ),
                      _mobileMenuTile(
                        palette: palette,
                        icon: Icons.info_outline_rounded,
                        label: 'About HotTea',
                        onTap: () {
                          Navigator.pop(ctx);
                          showAboutHotTeaDialog(
                            context,
                            onOpenPrivacy: _showPrivacyDisclosureDialog,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _mobileMenuTile({
    required BrowserPalette palette,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      leading: Icon(icon, size: 19, color: palette.textSecondary),
      title: Text(
        label,
        style: TextStyle(fontSize: 14, color: palette.textPrimary),
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeTab = _activeTab;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyT, meta: true): () => _createNewTab(),
        const SingleActivator(LogicalKeyboardKey.keyT, control: true): () => _createNewTab(),
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true, shift: true): () =>
            _createNewTab(null, true),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true, shift: true): () =>
            _createNewTab(null, true),
        const SingleActivator(LogicalKeyboardKey.keyW, meta: true): () =>
            _closeTab(_activeTabIndex),
        const SingleActivator(LogicalKeyboardKey.keyW, control: true): () =>
            _closeTab(_activeTabIndex),
        const SingleActivator(LogicalKeyboardKey.keyR, meta: true): () => _activeTab.reload(),
        const SingleActivator(LogicalKeyboardKey.keyR, control: true): () => _activeTab.reload(),
        const SingleActivator(LogicalKeyboardKey.keyL, meta: true): _focusAddressBar,
        const SingleActivator(LogicalKeyboardKey.keyL, control: true): _focusAddressBar,
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): _toggleFindInPage,
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): _toggleFindInPage,
        const SingleActivator(LogicalKeyboardKey.keyD, meta: true): _toggleBookmark,
        const SingleActivator(LogicalKeyboardKey.keyD, control: true): _toggleBookmark,
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_isFindInPageVisible) {
            _closeFindInPage();
          } else if (_desktopActivePanel != null) {
            setState(() => _desktopActivePanel = null);
          }
        },
        const SingleActivator(LogicalKeyboardKey.bracketLeft, meta: true): () {
          if (_activeTab.canGoBack) _activeTab.goBack();
        },
        const SingleActivator(LogicalKeyboardKey.bracketLeft, control: true): () {
          if (_activeTab.canGoBack) _activeTab.goBack();
        },
        const SingleActivator(LogicalKeyboardKey.bracketRight, meta: true): () {
          if (_activeTab.canGoForward) _activeTab.goForward();
        },
        const SingleActivator(LogicalKeyboardKey.bracketRight, control: true): () {
          if (_activeTab.canGoForward) _activeTab.goForward();
        },
        const SingleActivator(LogicalKeyboardKey.equal, meta: true): () {
          _activeTab.zoomIn().then((_) {
            if (mounted) setState(() {});
          });
        },
        const SingleActivator(LogicalKeyboardKey.equal, control: true): () {
          _activeTab.zoomIn().then((_) {
            if (mounted) setState(() {});
          });
        },
        const SingleActivator(LogicalKeyboardKey.minus, meta: true): () {
          _activeTab.zoomOut().then((_) {
            if (mounted) setState(() {});
          });
        },
        const SingleActivator(LogicalKeyboardKey.minus, control: true): () {
          _activeTab.zoomOut().then((_) {
            if (mounted) setState(() {});
          });
        },
        const SingleActivator(LogicalKeyboardKey.digit0, meta: true): () {
          _activeTab.resetZoom().then((_) {
            if (mounted) setState(() {});
          });
        },
        const SingleActivator(LogicalKeyboardKey.digit0, control: true): () {
          _activeTab.resetZoom().then((_) {
            if (mounted) setState(() {});
          });
        },
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          return isMobile
              ? _buildMobileScaffold(context, activeTab)
              : _buildDesktopScaffold(context, activeTab, constraints.maxWidth);
        },
      ),
    );
  }

  // --- MOBILE BROWSER LAYOUT ---
  Widget _buildMobileScaffold(BuildContext context, BrowserTab activeTab) {
    final palette = GlassTheme.of(context);

    if (_mobileActiveSection != null) {
      return Scaffold(
        backgroundColor: palette.background,
        appBar: GlassToolbar(
          height: MediaQuery.paddingOf(context).top + 48,
          color: palette.toolbarGlass,
          borderBottom: true,
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top, left: 4, right: 12),
          child: Row(
            children: [
              IconButton(
                icon: Icon(Icons.arrow_back_rounded, size: 20, color: palette.textPrimary),
                tooltip: 'Return to Browser',
                onPressed: () => setState(() => _mobileActiveSection = null),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _sectionTitle(_mobileActiveSection!),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: _buildSectionBody(_mobileActiveSection!, isMobile: true),
        ),
      );
    }

    final host = activeTab.currentUrl?.host ?? '';
    final isProtected = _shieldConfig.isShieldEnabledForHost(host);

    return Scaffold(
      backgroundColor: palette.background,
      body: Column(
        children: [
          if (!_isMobileTabSwitcherOpen)
            MobileAddressToolbar(
              activeTab: activeTab,
              urlController: _urlController,
              urlFocusNode: _urlFocusNode,
              isShieldProtected: isProtected,
              onSubmitted: _onNavigate,
              onOpenSiteInfo: () => showSiteShieldSheet(
                context: context,
                activeTab: activeTab,
                shieldConfig: _shieldConfig,
                onUpdateConfig: _updateShieldConfig,
              ),
            )
          else
            SizedBox(height: MediaQuery.paddingOf(context).top),
          Expanded(
            child: _isMobileTabSwitcherOpen
                ? SafeArea(
                    top: false,
                    child: MobileTabOverview(
                      tabs: _tabs,
                      activeTabIndex: _activeTabIndex,
                      onSelectTab: _selectTab,
                      onCloseTab: _closeTab,
                      onNewTab: () => _createNewTab(),
                      onNewPrivateTab: () => _createNewTab(null, true),
                      onDone: () => setState(() => _isMobileTabSwitcherOpen = false),
                    ),
                  )
                : Column(
                    children: [
                      if (_isFindInPageVisible) _buildFindInPageBar(activeTab),
                      Expanded(
                        child: _buildViewportContent(activeTab),
                      ),
                    ],
                  ),
          ),
          if (!_isMobileTabSwitcherOpen)
            MobileBottomBar(
              activeTab: activeTab,
              tabCount: _tabs.length,
              onNewTab: () => _createNewTab(),
              onOpenTabOverview: () => setState(() => _isMobileTabSwitcherOpen = true),
              onOpenMoreActions: () => _showMobileMenuSheet(context, activeTab),
            ),
        ],
      ),
    );
  }

  // --- DESKTOP BROWSER LAYOUT ---
  Widget _buildDesktopScaffold(
    BuildContext context,
    BrowserTab activeTab,
    double totalWidth,
  ) {
    final palette = GlassTheme.of(context);
    final host = activeTab.currentUrl?.host ?? '';
    final isProtected = _shieldConfig.isShieldEnabledForHost(host);
    final panelWidth = (totalWidth * 0.36).clamp(320.0, 400.0);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(82),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrowserTabBar(
              tabs: _tabs,
              activeTabIndex: _activeTabIndex,
              onSelectTab: _selectTab,
              onCloseTab: _closeTab,
              onNewTab: () => _createNewTab(),
            ),
            BrowserNavigationToolbar(
              activeTab: activeTab,
              urlController: _urlController,
              urlFocusNode: _urlFocusNode,
              isCurrentUrlBookmarked: _isCurrentUrlBookmarked,
              isShieldProtected: isProtected,
              onSubmitted: _onNavigate,
              onToggleBookmark: _toggleBookmark,
              onOpenSiteInfo: () => showSiteShieldSheet(
                context: context,
                activeTab: activeTab,
                shieldConfig: _shieldConfig,
                onUpdateConfig: _updateShieldConfig,
              ),
              onMenuAction: _handleDesktopMenuAction,
              onZoomIn: () {
                activeTab.zoomIn().then((_) {
                  if (mounted) setState(() {});
                });
              },
              onZoomOut: () {
                activeTab.zoomOut().then((_) {
                  if (mounted) setState(() {});
                });
              },
              onResetZoom: () {
                activeTab.resetZoom().then((_) {
                  if (mounted) setState(() {});
                });
              },
              onNavigateHome: _homepageUrl != 'about:blank' ? _navigateToHome : null,
            ),
          ],
        ),
      ),
      body: AmbientCanvasBackground(
        child: Column(
          children: [
            if (activeTab.isLoading)
              LinearProgressIndicator(
                value: activeTab.progress > 0 ? activeTab.progress : null,
                minHeight: 2,
                backgroundColor: Colors.transparent,
                valueColor: AlwaysStoppedAnimation<Color>(
                  activeTab.isPrivate ? palette.privateAccent : palette.accent,
                ),
              ),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: ColoredBox(
                      color: palette.surface,
                      child: Column(
                        children: [
                          if (_isFindInPageVisible) _buildFindInPageBar(activeTab),
                          Expanded(
                            child: _buildViewportContent(activeTab),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_desktopActivePanel != null)
                    Container(
                      width: panelWidth,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        border: Border(left: BorderSide(color: palette.border)),
                      ),
                      child: Column(
                        children: [
                          Container(
                            height: 40,
                            padding: const EdgeInsets.only(left: 14, right: 6),
                            decoration: BoxDecoration(
                              color: palette.background,
                              border: Border(bottom: BorderSide(color: palette.border)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _sectionTitle(_desktopActivePanel!),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                                GlassIconButton(
                                  size: 28,
                                  iconSize: 16,
                                  tooltip: 'Close Panel',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () =>
                                      setState(() => _desktopActivePanel = null),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: _buildSectionBody(_desktopActivePanel!, isMobile: false),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _sectionTitle(String key) {
    return switch (key) {
      'bookmarks' => 'Bookmarks',
      'history' => 'History',
      'downloads' => 'Downloads',
      'settings' => 'Settings',
      'ai' => 'AI Assistant',
      'notes' => 'Research Notes',
      _ => 'HotTea',
    };
  }

  Widget _buildSectionBody(String key, {required bool isMobile}) {
    switch (key) {
      case 'bookmarks':
        return BookmarksListView(
          bookmarks: _bookmarks,
          filterController: _bookmarksFilterController,
          filterQuery: _bookmarksFilterQuery,
          onFilterChanged: (val) => setState(() => _bookmarksFilterQuery = val.trim()),
          onClearFilter: () {
            setState(() {
              _bookmarksFilterController.clear();
              _bookmarksFilterQuery = '';
            });
          },
          onOpenBookmark: (b) {
            if (b.isValidUrl) {
              _loadUrlInActiveTab(b.url);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Invalid bookmark URL.')),
              );
            }
          },
          onOpenInNewTab: (url) => _createNewTab(url),
          onDeleteBookmark: (id) async {
            try {
              await _persistenceRepo.deleteBookmark(id);
              await _refreshBookmarks();
            } catch (_) {}
          },
          onBookmarkActivePage: _toggleBookmark,
        );

      case 'history':
        return HistoryListView(
          history: _history,
          filterController: _historyFilterController,
          filterQuery: _historyFilterQuery,
          onFilterChanged: (val) => setState(() => _historyFilterQuery = val.trim()),
          onClearFilter: () {
            setState(() {
              _historyFilterController.clear();
              _historyFilterQuery = '';
            });
          },
          onOpenUrl: (url) => _loadUrlInActiveTab(url),
          onOpenInNewTab: (url) => _createNewTab(url),
          onDeleteEntry: (id) async {
            try {
              await _persistenceRepo.deleteHistoryEntry(id);
              await _refreshHistory();
            } catch (_) {}
          },
          onClearAllHistory: _confirmAndClearHistory,
        );

      case 'downloads':
        return ValueListenableBuilder<List<DownloadItem>>(
          valueListenable: DownloadManager.instance.downloadsNotifier,
          builder: (context, downloads, _) {
            return DownloadsListView(
              downloads: downloads,
              onCancelDownload: (id) => DownloadManager.instance.cancelDownload(id),
              onClearCompleted: () => DownloadManager.instance.clearCompleted(),
              onRetryDownload: (id) => DownloadManager.instance.retryDownload(id),
              onOpenDownload: (item) {
                if (item.localPath != null) {
                  Clipboard.setData(ClipboardData(text: item.localPath!));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Saved at ${item.localPath} (path copied)')),
                  );
                }
              },
            );
          },
        );

      case 'settings':
        return BrowserSettingsView(
          currentThemeMode: _currentThemeMode,
          onThemeModeChanged: _updateThemeMode,
          selectedSearchEngine: _selectedSearchEngine,
          onSearchEngineChanged: _selectSearchEngine,
          homepageController: _homepageController,
          onSaveHomepage: _updateHomepage,
          activePageUrl: _activeTab.currentUrl,
          restoreSessionEnabled: _restoreSessionEnabled,
          onToggleRestoreSession: _toggleRestoreSession,
          shieldConfig: _shieldConfig,
          onUpdateShieldConfig: _updateShieldConfig,
          onClearCache: () async {
            await _activeTab.clearCache();
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Browser cache cleared.')),
            );
          },
          onClearHistory: _confirmAndClearHistory,
          onOpenPrivacyGuarantees: _showPrivacyDisclosureDialog,
          onOpenAiAssistant: () {
            setState(() {
              if (isMobile) {
                _mobileActiveSection = 'ai';
              } else {
                _desktopActivePanel = 'ai';
              }
            });
          },
          aiGateway: _aiGateway,
          aiBaseUrlController: _aiBaseUrlController,
          aiModelController: _aiModelController,
          aiApiKeyController: _aiApiKeyController,
          isAiApiKeyObscured: _isAiApiKeyObscured,
          onToggleAiKeyObscured: () =>
              setState(() => _isAiApiKeyObscured = !_isAiApiKeyObscured),
          onSelectAiProvider: (providerId) {
            setState(() {
              _aiGateway.setActiveProvider(providerId);
              _aiBaseUrlController.text = _aiGateway.activeConfig.baseUrl;
              _aiModelController.text = _aiGateway.activeConfig.model;
              _aiApiKeyController.text = _aiGateway.activeConfig.apiKey;
            });
            _saveAiSettings();
          },
          onSaveAiSettings: _saveAiSettings,
        );

      case 'ai':
        return _buildAiGatewayView(isMobile: isMobile);

      case 'notes':
      default:
        return _buildResearchWorkspaceView(isMobile: isMobile);
    }
  }

  Widget _buildFindInPageBar(BrowserTab tab) {
    final palette = GlassTheme.of(context);
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 16, color: palette.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _findController,
              focusNode: _findFocusNode,
              style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
              decoration: InputDecoration(
                hintText: 'Find in page',
                hintStyle: TextStyle(color: palette.textMuted, fontSize: 12.5),
                isDense: true,
                border: InputBorder.none,
              ),
              onChanged: (text) => tab.findInPage(text, forward: true),
              onSubmitted: (text) => tab.findInPage(text, forward: true),
            ),
          ),
          GlassIconButton(
            size: 26,
            iconSize: 18,
            tooltip: 'Previous match',
            icon: const Icon(Icons.keyboard_arrow_up_rounded),
            onPressed: () => tab.findInPage(_findController.text, forward: false),
          ),
          GlassIconButton(
            size: 26,
            iconSize: 18,
            tooltip: 'Next match',
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
            onPressed: () => tab.findInPage(_findController.text, forward: true),
          ),
          GlassIconButton(
            size: 26,
            iconSize: 16,
            tooltip: 'Close find bar',
            icon: const Icon(Icons.close_rounded),
            onPressed: _closeFindInPage,
          ),
        ],
      ),
    );
  }

  Widget _buildViewportContent(BrowserTab activeTab) {
    if (activeTab.error != null) {
      return _buildErrorRecoveryView(activeTab.error!, activeTab.currentUrl);
    }

    final urlStr = activeTab.currentUrl?.toString();
    if (urlStr == null || urlStr == 'about:blank' || urlStr.isEmpty) {
      return BrowserNewTabView(
        searchController: _hubSearchController,
        bookmarks: _bookmarks,
        history: _history,
        onSubmitSearch: _onNavigate,
        onOpenUrl: _loadUrlInActiveTab,
      );
    }

    if (kIsWeb && _isSearchProviderHost(activeTab.currentUrl)) {
      return _buildWebSearchProviderFallback(activeTab.currentUrl!);
    }

    return KeyedSubtree(
      key: ValueKey(activeTab.id),
      child: activeTab.engine.buildWidget(context),
    );
  }

  Widget _buildErrorRecoveryView(BrowserNavigationError error, Uri? failedUrl) {
    final palette = GlassTheme.of(context);
    return ColoredBox(
      color: palette.background,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.wifi_off_rounded, color: palette.textMuted, size: 28),
                const SizedBox(height: 14),
                Text(
                  'Can’t Open This Page',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.message,
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (failedUrl != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    failedUrl.toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: palette.textMuted),
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        _activeTab.clearError();
                        _activeTab.reload();
                      },
                      child: const Text('Reload'),
                    ),
                    if (_activeTab.canGoBack)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: palette.textPrimary,
                          side: BorderSide(color: palette.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          _activeTab.clearError();
                          _activeTab.goBack();
                        },
                        child: const Text('Go Back'),
                      ),
                    if (failedUrl != null && failedUrl.host.isNotEmpty)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: palette.textPrimary,
                          side: BorderSide(color: palette.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          _activeTab.clearError();
                          _onNavigate(failedUrl.host);
                        },
                        child: Text('Search "${failedUrl.host}"'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _isSearchProviderHost(Uri? url) {
    if (url == null) return false;
    final host = url.host.toLowerCase();
    return host.contains('google.') ||
        host.contains('duckduckgo.') ||
        host.contains('bing.') ||
        host.contains('brave.');
  }

  Widget _buildWebSearchProviderFallback(Uri url) {
    final palette = GlassTheme.of(context);
    return ColoredBox(
      color: palette.background,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  url.host,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'This search provider blocks iframe embedding in web builds. Open in a browser tab to view results.',
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Open Search Results'),
                  onPressed: () => launchExternalWebUrl(url.toString()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveAiSettings() async {
    final activeId = _aiGateway.activeConfig.id;
    final updatedConfig = _aiGateway.activeConfig.copyWith(
      baseUrl: _aiBaseUrlController.text.trim().isEmpty
          ? _aiGateway.activeConfig.baseUrl
          : _aiBaseUrlController.text.trim(),
      model: _aiModelController.text.trim().isEmpty
          ? _aiGateway.activeConfig.model
          : _aiModelController.text.trim(),
      apiKey: _aiApiKeyController.text.trim(),
    );
    _aiGateway.updateProviderConfig(updatedConfig);

    if (_isRepoInitialized) {
      try {
        await _persistenceRepo.setSetting('ai_provider_id', activeId);
        await _persistenceRepo.setSetting('ai_base_url', updatedConfig.baseUrl);
        await _persistenceRepo.setSetting('ai_model', updatedConfig.model);
        await _persistenceRepo.setSetting('ai_api_key', updatedConfig.apiKey);
      } catch (_) {}
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('AI provider settings saved.')),
      );
    }
  }

  // --- OPTIONAL RESEARCH NOTES & EVIDENCE VIEW ---
  Widget _buildResearchWorkspaceView({required bool isMobile}) {
    final palette = GlassTheme.of(context);
    return ColoredBox(
      color: palette.surface,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: palette.background,
              border: Border(bottom: BorderSide(color: palette.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _researchSegmentChip(
                          palette,
                          'evidence',
                          'Evidence (${_evidenceList.length})',
                        ),
                        const SizedBox(width: 6),
                        _researchSegmentChip(
                          palette,
                          'sources',
                          'Sources (${_sources.length})',
                        ),
                        const SizedBox(width: 6),
                        _researchSegmentChip(
                          palette,
                          'notes',
                          'Notes (${_notes.length})',
                        ),
                      ],
                    ),
                  ),
                ),
                GlassIconButton(
                  size: 28,
                  iconSize: 16,
                  tooltip: 'Clip Evidence from Active Webpage',
                  icon: _isExtractingPage
                      ? SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.6,
                            color: palette.accent,
                          ),
                        )
                      : const Icon(Icons.content_cut_outlined),
                  onPressed: _isExtractingPage ? null : _extractCurrentPageAndOpenClipModal,
                ),
              ],
            ),
          ),
          Expanded(
            child: _activeResearchSubTab == 'evidence'
                ? _buildEvidenceSubView(palette, isMobile: isMobile)
                : _activeResearchSubTab == 'sources'
                    ? _buildSourcesSubView(palette)
                    : _buildNotesSubView(palette),
          ),
        ],
      ),
    );
  }

  Widget _researchSegmentChip(BrowserPalette palette, String key, String label) {
    final selected = _activeResearchSubTab == key;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11.5)),
      selected: selected,
      selectedColor: palette.accent,
      backgroundColor: palette.surface,
      side: BorderSide(color: selected ? palette.accent : palette.border),
      labelStyle: TextStyle(
        color: selected ? Colors.white : palette.textPrimary,
        fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
      ),
      visualDensity: VisualDensity.compact,
      onSelected: (val) {
        if (val) setState(() => _activeResearchSubTab = key);
      },
    );
  }

  Widget _buildEvidenceSubView(BrowserPalette palette, {required bool isMobile}) {
    return Column(
      children: [
        if (_evidenceList.isNotEmpty || _evidenceFilterQuery.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: TextField(
              controller: _evidenceFilterController,
              style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search passages, annotations, or sources...',
                hintStyle: TextStyle(fontSize: 12, color: palette.textMuted),
                prefixIcon: Icon(Icons.search_rounded, size: 16, color: palette.textMuted),
                suffixIcon: _evidenceFilterQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, size: 14, color: palette.textSecondary),
                        onPressed: () {
                          _evidenceFilterController.clear();
                          setState(() => _evidenceFilterQuery = '');
                          _refreshEvidence();
                        },
                      )
                    : null,
                filled: true,
                fillColor: palette.addressBarBg,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: palette.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: palette.border),
                ),
              ),
              onChanged: (val) {
                setState(() => _evidenceFilterQuery = val.trim());
                _refreshEvidence();
              },
            ),
          ),
        Expanded(
          child: _evidenceList.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.content_cut_outlined, size: 28, color: palette.textMuted),
                        const SizedBox(height: 10),
                        Text(
                          'No Evidence Clipped',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette.textPrimary,
                            side: BorderSide(color: palette.border),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: _extractCurrentPageAndOpenClipModal,
                          child: const Text(
                            'Clip from Active Page',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: _evidenceList.length,
                  separatorBuilder: (_, _) => Divider(height: 1, color: palette.border),
                  itemBuilder: (context, index) {
                    final e = _evidenceList[index];
                    return Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  e.sourceTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                padding: EdgeInsets.zero,
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 15,
                                  color: palette.textSecondary,
                                ),
                                tooltip: 'Edit Evidence',
                                onPressed: () => _showEditEvidenceModal(e),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                padding: EdgeInsets.zero,
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 15,
                                  color: palette.textMuted,
                                ),
                                tooltip: 'Delete Evidence',
                                onPressed: () async {
                                  if (e.id != null) {
                                    await _persistenceRepo.deleteEvidence(e.id!);
                                    await _refreshEvidence();
                                  }
                                },
                              ),
                            ],
                          ),
                          InkWell(
                            onTap: () => _loadUrlInActiveTab(e.sourceUrl),
                            child: Text(
                              e.sourceUrl.toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: palette.accent),
                            ),
                          ),
                          if (e.topic != null && e.topic!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Topic: ${e.topic!}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.only(left: 10, top: 4, bottom: 4),
                            decoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(color: palette.accent, width: 2),
                              ),
                            ),
                            child: SelectableText(
                              '"${e.passage}"',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.45,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          if (e.annotation != null && e.annotation!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              e.annotation!,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontStyle: FontStyle.italic,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                          if (e.tags.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: e.tags
                                  .map(
                                    (t) => Text(
                                      '#$t',
                                      style: TextStyle(fontSize: 11, color: palette.accent),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: () async {
                                  final citation =
                                      '\n\n> ${e.passage}\n-- [${e.sourceTitle}](${e.sourceUrl})\n';
                                  if (_selectedNote != null) {
                                    final updated = _selectedNote!.copyWith(
                                      content: _selectedNote!.content + citation,
                                    );
                                    await _persistenceRepo.updateNote(updated);
                                    await _refreshNotes();
                                  } else {
                                    final newNote = await _persistenceRepo.createNote(
                                      title: 'Notes: ${e.sourceTitle}',
                                      content: citation,
                                      sourceUrl: e.sourceUrl,
                                    );
                                    await _refreshNotes();
                                    _selectNote(newNote);
                                  }
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Appended to note.')),
                                    );
                                  }
                                },
                                child: Text(
                                  'Append to Note',
                                  style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: () {
                                  if (e.id != null) {
                                    setState(() {
                                      _selectedEvidenceIdsForAi.add(e.id!);
                                      if (isMobile) {
                                        _mobileActiveSection = 'ai';
                                      } else {
                                        _desktopActivePanel = 'ai';
                                      }
                                    });
                                  }
                                },
                                child: Text(
                                  'Send to AI',
                                  style: TextStyle(fontSize: 11.5, color: palette.accent),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSourcesSubView(BrowserPalette palette) {
    if (_sources.isEmpty) {
      return Center(
        child: Text(
          'No Webpage Sources Saved',
          style: TextStyle(fontSize: 13, color: palette.textSecondary),
        ),
      );
    }

    return ListView.separated(
      itemCount: _sources.length,
      separatorBuilder: (_, _) => Divider(height: 1, color: palette.border),
      itemBuilder: (context, index) {
        final s = _sources[index];
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 16,
                      color: palette.textMuted,
                    ),
                    onPressed: () async {
                      if (s.id != null) {
                        await _persistenceRepo.deleteSource(s.id!);
                        await _refreshSources();
                      }
                    },
                  ),
                ],
              ),
              InkWell(
                onTap: () => _loadUrlInActiveTab(s.url),
                child: Text(
                  s.url.toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: palette.accent),
                ),
              ),
              if (s.author != null || s.publishedDate != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${s.author != null ? '${s.author}  ' : ''}${s.publishedDate ?? ''}',
                  style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: () => _showSourceDetailsModal(s),
                    child: Text(
                      'Details & Headings',
                      style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: () => _showCaptureEvidenceModal(initialSource: s),
                    child: Text(
                      'Clip',
                      style: TextStyle(fontSize: 11.5, color: palette.accent),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNotesSubView(BrowserPalette palette) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _notes.isEmpty
                    ? Text(
                        'Markdown Notes',
                        style: TextStyle(fontSize: 12, color: palette.textSecondary),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _notes.map((note) {
                            final isSelected = _selectedNote?.id == note.id;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  note.title,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: isSelected ? Colors.white : palette.textPrimary,
                                  ),
                                ),
                                selected: isSelected,
                                selectedColor: palette.accent,
                                backgroundColor: palette.background,
                                side: BorderSide(
                                  color: isSelected ? palette.accent : palette.border,
                                ),
                                onSelected: (val) {
                                  if (val) _selectNote(note);
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
              ),
              GlassIconButton(
                size: 28,
                iconSize: 17,
                tooltip: 'New Note',
                icon: const Icon(Icons.add_rounded),
                onPressed: () async {
                  final created = await _persistenceRepo.createNote(
                    title: 'Untitled Note',
                    content: '',
                    sourceUrl: _activeTab.currentUrl,
                  );
                  await _refreshNotes();
                  _selectNote(created);
                },
              ),
              if (_selectedNote != null)
                GlassIconButton(
                  size: 28,
                  iconSize: 16,
                  tooltip: 'Delete Note',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () async {
                    if (_selectedNote?.id != null) {
                      await _persistenceRepo.deleteNote(_selectedNote!.id!);
                      _selectedNote = null;
                      await _refreshNotes();
                    }
                  },
                ),
            ],
          ),
        ),
        Expanded(
          child: _selectedNote == null
              ? Center(
                  child: Text(
                    'No notes yet. Click + to add a note.',
                    style: TextStyle(color: palette.textMuted, fontSize: 12.5),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _noteTitleController,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: palette.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Note title',
                          hintStyle: TextStyle(color: palette.textMuted),
                          isDense: true,
                          border: UnderlineInputBorder(
                            borderSide: BorderSide(color: palette.border),
                          ),
                        ),
                        onChanged: (val) {
                          if (_selectedNote != null) {
                            final updated = _selectedNote!.copyWith(title: val);
                            setState(() {
                              _selectedNote = updated;
                              final idx = _notes.indexWhere((n) => n.id == updated.id);
                              if (idx != -1) _notes[idx] = updated;
                            });
                            _persistenceRepo.updateNote(updated).catchError((_) {});
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: TextField(
                          controller: _noteContentController,
                          maxLines: null,
                          expands: true,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: palette.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Write notes...',
                            hintStyle: TextStyle(color: palette.textMuted),
                            border: InputBorder.none,
                          ),
                          onChanged: (val) {
                            if (_selectedNote != null) {
                              final updated = _selectedNote!.copyWith(content: val);
                              _selectedNote = updated;
                              final idx = _notes.indexWhere((n) => n.id == updated.id);
                              if (idx != -1) _notes[idx] = updated;
                              _persistenceRepo.updateNote(updated).catchError((_) {});
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  // --- OPTIONAL AI ASSISTANT VIEW (REACHABLE VIA SETTINGS) ---
  Future<bool> _showCloudConsentDialog(ExternalTransmissionDisclosure disclosure) async {
    final palette = GlassTheme.of(context);
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Cloud Transmission Consent',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'HotTea guarantees explicit consent before any data leaves your device.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Provider: ${disclosure.providerName}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Endpoint: ${disclosure.endpoint}',
                        style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Model: ${disclosure.model}',
                        style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (disclosure.hasResearchContext) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Attached Research Context (${disclosure.attachedPassages.length} passages):',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...disclosure.attachedPassages.map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• ${p.title}',
                        style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel Request', style: TextStyle(color: palette.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Authorize & Transmit'),
          ),
        ],
      ),
    );
    return result == true;
  }

  void _showResearchNoteSelector() {
    showModalBottomSheet<void>(
      isScrollControlled: true,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final palette = GlassTheme.of(ctx);
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.72,
            ),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              border: Border(top: BorderSide(color: palette.border)),
            ),
            padding: const EdgeInsets.all(16),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Select Research Notes for Context',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _selectedNoteIdsForAi.clear();
                            _selectedEvidenceIdsForAi.clear();
                          });
                          setSheetState(() {});
                        },
                        child: Text(
                          'Clear All',
                          style: TextStyle(fontSize: 12, color: palette.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_notes.isEmpty && _evidenceList.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          'No saved notes or clippings.',
                          style: TextStyle(color: palette.textMuted, fontSize: 12.5),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView(
                        children: [
                          ..._evidenceList.map((e) {
                            final eId = e.id;
                            final isSelected =
                                eId != null && _selectedEvidenceIdsForAi.contains(eId);
                            return CheckboxListTile(
                              dense: true,
                              value: isSelected,
                              activeColor: palette.accent,
                              title: Text(
                                e.sourceTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                              ),
                              subtitle: Text(
                                '"${e.passage}"',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, color: palette.textMuted),
                              ),
                              onChanged: (val) {
                                if (eId == null) return;
                                setState(() {
                                  if (val == true) {
                                    _selectedEvidenceIdsForAi.add(eId);
                                  } else {
                                    _selectedEvidenceIdsForAi.remove(eId);
                                  }
                                });
                                setSheetState(() {});
                              },
                            );
                          }),
                          ..._notes.map((note) {
                            final noteId = note.id;
                            final isSelected =
                                noteId != null && _selectedNoteIdsForAi.contains(noteId);
                            return CheckboxListTile(
                              dense: true,
                              value: isSelected,
                              activeColor: palette.accent,
                              title: Text(
                                note.title,
                                style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                              ),
                              subtitle: Text(
                                note.content,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, color: palette.textMuted),
                              ),
                              onChanged: (val) {
                                if (noteId == null) return;
                                setState(() {
                                  if (val == true) {
                                    _selectedNoteIdsForAi.add(noteId);
                                  } else {
                                    _selectedNoteIdsForAi.remove(noteId);
                                  }
                                });
                                setSheetState(() {});
                              },
                            );
                          }),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accent,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        'Done (${_selectedNoteIdsForAi.length + _selectedEvidenceIdsForAi.length} selected)',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _sendAiRequest() async {
    final prompt = _aiPromptController.text.trim();
    if (prompt.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a prompt before sending.')),
      );
      return;
    }

    final attachedPassages = [
      ..._notes
          .where((n) => n.id != null && _selectedNoteIdsForAi.contains(n.id))
          .map(
            (n) => ResearchContextReference(
              title: n.title,
              contentSnippet: n.content,
              sourceUrl: n.sourceUrl,
            ),
          ),
      ..._evidenceList
          .where((e) => e.id != null && _selectedEvidenceIdsForAi.contains(e.id))
          .map(
            (e) => ResearchContextReference(
              title: '${e.sourceTitle} [Evidence]',
              contentSnippet: e.passage,
              sourceUrl: e.sourceUrl,
            ),
          ),
    ];

    final activeConfig = _aiGateway.activeConfig;
    final request = AiRequest.prompt(
      prompt: prompt,
      providerId: activeConfig.id,
      model: activeConfig.model,
      researchContext: attachedPassages,
    );

    final policy = AiConsentPolicy();
    final disclosure = policy.createDisclosure(config: activeConfig, request: request);

    if (disclosure.target == AiExecutionTarget.externalProvider) {
      final consentGiven = await _showCloudConsentDialog(disclosure);
      if (!consentGiven) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Request cancelled. No data transmitted.')),
          );
        }
        return;
      }
    }

    setState(() {
      _isAiExecuting = true;
      _aiError = null;
      _lastAiResponse = null;
    });

    try {
      final response = await _aiGateway.complete(request, userConsentGiven: true);
      if (mounted) {
        setState(() => _lastAiResponse = response);
      }
    } on AiProviderException catch (e) {
      if (mounted) {
        setState(() => _aiError = e.userMessage);
      }
    } on LocalInferenceFailureException catch (e) {
      if (mounted) {
        setState(() => _aiError = e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _aiError = 'Error: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isAiExecuting = false);
      }
    }
  }

  Future<void> _saveAiResponseAsNote(AiResponse response) async {
    try {
      final title = 'Note: ${_aiPromptController.text.trim()}';
      final sourceUri = Uri.tryParse(_aiGateway.activeConfig.baseUrl);
      final created = await _persistenceRepo.createNote(
        title: title.length > 60 ? '${title.substring(0, 57)}...' : title,
        content: response.text,
        sourceUrl: sourceUri,
      );
      await _refreshNotes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved to notes (#${created.id}).')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save note: $e')),
        );
      }
    }
  }

  Widget _buildAiGatewayView({required bool isMobile}) {
    final palette = GlassTheme.of(context);
    final activeConfig = _aiGateway.activeConfig;
    final isLocal = activeConfig.isLocal;

    return ColoredBox(
      color: palette.background,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            isLocal ? 'Local On-Device Execution Target' : 'Hosted Cloud Execution Target',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isLocal
                ? 'Local runtime is planned and never falls back to cloud silently.'
                : 'Connects to ${activeConfig.baseUrl} with explicit consent.',
            style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
          ),
          const SizedBox(height: 14),
          Text(
            'Inference Provider',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _aiGateway.availableProviders.map((p) {
              final isSelected = p.id == activeConfig.id;
              final cap = _aiGateway.getCapability(p.id);
              return ChoiceChip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  '${p.name}${cap.isLocal ? ' (Planned)' : ''}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isSelected ? Colors.white : palette.textPrimary,
                  ),
                ),
                selected: isSelected,
                selectedColor: palette.accent,
                backgroundColor: palette.surface,
                side: BorderSide(color: isSelected ? palette.accent : palette.border),
                onSelected: (val) {
                  if (val) {
                    setState(() => _aiGateway.setActiveProvider(p.id));
                  }
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Context (${_selectedNoteIdsForAi.length + _selectedEvidenceIdsForAi.length} selected)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.textPrimary,
                  side: BorderSide(color: palette.border),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: _showResearchNoteSelector,
                child: const Text('Select Notes', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
          if (_selectedNoteIdsForAi.isNotEmpty || _selectedEvidenceIdsForAi.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ..._notes
                    .where((n) => n.id != null && _selectedNoteIdsForAi.contains(n.id))
                    .map(
                      (n) => Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: palette.surface,
                        side: BorderSide(color: palette.border),
                        label: Text(
                          n.title,
                          style: TextStyle(fontSize: 11, color: palette.textPrimary),
                        ),
                        onDeleted: () => setState(() => _selectedNoteIdsForAi.remove(n.id)),
                      ),
                    ),
                ..._evidenceList
                    .where((e) => e.id != null && _selectedEvidenceIdsForAi.contains(e.id))
                    .map(
                      (e) => Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: palette.surface,
                        side: BorderSide(color: palette.border),
                        label: Text(
                          e.sourceTitle,
                          style: TextStyle(fontSize: 11, color: palette.textPrimary),
                        ),
                        onDeleted: () =>
                            setState(() => _selectedEvidenceIdsForAi.remove(e.id)),
                      ),
                    ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'Prompt',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _aiPromptController,
            maxLines: 4,
            minLines: 3,
            style: TextStyle(fontSize: 13, color: palette.textPrimary),
            decoration: InputDecoration(
              hintText: 'Enter prompt...',
              hintStyle: TextStyle(fontSize: 12.5, color: palette.textMuted),
              filled: true,
              fillColor: palette.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.accent),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: _isAiExecuting ? null : _sendAiRequest,
                child: const Text('Send to AI', style: TextStyle(fontSize: 12.5)),
              ),
              if (_isAiExecuting) ...[
                const SizedBox(width: 10),
                TextButton(
                  onPressed: () {
                    _aiGateway.cancelCurrentRequest();
                    setState(() => _isAiExecuting = false);
                  },
                  child: Text('Cancel', style: TextStyle(color: palette.danger)),
                ),
              ],
              const Spacer(),
              IconButton(
                icon: Icon(Icons.settings_outlined, size: 18, color: palette.textSecondary),
                tooltip: 'Provider Settings',
                onPressed: () {
                  setState(() {
                    if (isMobile) {
                      _mobileActiveSection = 'settings';
                    } else {
                      _desktopActivePanel = 'settings';
                    }
                  });
                },
              ),
            ],
          ),
          if (_aiError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.danger.withAlpha(110)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI Request Failed',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: palette.danger,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _aiError!,
                    style: TextStyle(fontSize: 12, color: palette.textSecondary),
                  ),
                ],
              ),
            ),
          ],
          if (_lastAiResponse != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_lastAiResponse!.usage != null) ...[
                    Text(
                      'Tokens: prompt ${_lastAiResponse!.usage!.promptTokens}, completion ${_lastAiResponse!.usage!.completionTokens}, total ${_lastAiResponse!.usage!.totalTokens}',
                      style: TextStyle(fontSize: 11, color: palette.textMuted),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SelectableText(
                    _lastAiResponse!.text,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: palette.textPrimary,
                    ),
                  ),
                  if (_lastAiResponse!.sourceReferences.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Supplied Evidence Context (Not model-invented):',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.accent,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ..._lastAiResponse!.sourceReferences.map(
                      (ref) => Text(
                        '${ref.title}${ref.sourceUrl != null ? ' (${ref.sourceUrl})' : ''}',
                        style: TextStyle(fontSize: 11, color: palette.textSecondary),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: _lastAiResponse!.text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copied to clipboard.')),
                          );
                        },
                        child: Text(
                          'Copy',
                          style: TextStyle(fontSize: 12, color: palette.textSecondary),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _saveAiResponseAsNote(_lastAiResponse!),
                        child: Text(
                          'Clip to Notes',
                          style: TextStyle(fontSize: 12, color: palette.accent),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
