# HotTea — Browser Core Reliability Audit & Repair Report

**Date:** November 26, 2026  
**Project:** HotTea Flutter Browser  
**Scope:** Core navigation, URL/search parsing, multi-tab isolation, `InAppWebView` (`WKWebView`) lifecycle, UI ergonomics, SQLite persistence, HotTea Shield stability, regression testing, and macOS application verification.

---

## 1. Executive Summary

All audit, repair, automated testing, macOS release packaging, and live `WKWebView` verification objectives are complete:
- **`flutter analyze`**: Passed with **0 issues** (`No issues found!`).
- **`flutter test`**: Passed **112 / 112** automated unit and widget tests across 12 test suites (including 16 new regression tests in `test/browser_reliability_regression_test.dart`).
- **`flutter build macos`**: Built `build/macos/Build/Products/Release/HotTea.app` (**27.1 MB**) with `com.apple.security.app-sandbox`, `com.apple.security.network.client`, and `com.apple.security.files.downloads.read-write` verified via `codesign`.
- **Live macOS `WKWebView` + SQLite Verification**: Executed all **12 real browser checks** across two separate macOS processes, confirming Google load, search queries, bare-domain HTTPS navigation, back/forward WebKit BFCache navigation, multi-tab `KeepAlive` switching, tab closing, private-tab isolation, bookmark/history persistence, clean restart, and session restoration.

---

## 2. Architecture & Repository Assessment

HotTea decouples shared Flutter UI from native browser runtimes through `BrowserEngine`, backed by SQLite (`schema v3`) and `HotTeaShieldRules`:

```mermaid
flowchart LR
  UI["HotTeaWorkspaceScreen (UI & Tab State)"] --> Parser["AddressBarParser & UrlCleaner"]
  UI --> Tabs["BrowserTab (Per-Tab Stream Isolation)"]
  UI --> Repo["LocalPersistenceRepository (SQLite v3)"]
  Tabs --> Factory["BrowserEngineFactory"]
  Factory --> Native["InAppBrowserEngine (WKWebView / WebView / WebView2)"]
  Factory --> Mock["MockBrowserEngine (Headless Tests)"]
  Native --> Shield["HotTeaShieldRules (ContentBlockers + UserScript)"]
  Native --> Downloads["DownloadManager (Streaming HttpClient)"]
```

### Discrepancies vs. Earlier `platform_browser_analysis.md`
1. **macOS Toolchain Availability:** Contrary to the older report, full **Xcode 27.1 (`27A9275`)** and CocoaPods are installed and compile `flutter_inappwebview_macos` and `sqflite_darwin` cleanly.
2. **Modular Presentation Layer:** Browser chrome widgets live under `lib/features/browser/presentation/widgets/` (`browser_tab_bar.dart`, `browser_toolbar.dart`, `mobile_tab_overview.dart`, `new_tab_view.dart`, `browser_collections_views.dart`, `settings_and_shield_views.dart`). All reliability repairs were integrated directly into this structure.

---

## 3. Bugs Discovered & Root Causes

| ID | Area | Symptom / Failure Mode | Root Cause |
| :--- | :--- | :--- | :--- |
| **B-01** | **HotTea Shield JS** | Injected `UserScript` threw `SyntaxError` on parse on every page load, disabling client-side farbling, popup neutralization, and gate defusing. | `lib/features/browser/domain/hottea_shield_rules.dart` used Dart's `final href = this.href;` keyword inside raw JavaScript in `HTMLAnchorElement.prototype.click`. |
| **B-02** | **Per-Site Shield Toggle & DOM Mutator** | Pausing Shield for a site left WebKit `ContentBlocker` rules and `UserScript` hooks active; legitimate site drawers/modals lost `overflow: hidden`; `MutationObserver` inflated block counters every 150 ms. | `disabledDomains` was never wired into `ContentBlockerTrigger.unlessDomain` or checked in `getShieldUserScript()`; `defuseGatesAndOverlays()` unlocked `document.body` unconditionally and lacked a `data-hottea-defused` guard. |
| **B-03** | **URL Cleaner & History Sanitizer** | URLs where *all* query parameters were trackers (`?utm_source=ads`) or auth secrets (`?token=jwt&code=123`) retained the full query string; `deAmp()` dropped `#fragment`. | Dart's `Uri.replace(queryParameters: null)` preserves the existing query string rather than clearing it when the filtered map is empty; `uri.queryParameters` also collapsed multi-value keys. |
| **B-04** | **Address Bar Parser** | `999.999.999.999`, `https://example..com`, and `:99999` attempted invalid loads instead of falling back/rejecting; `localhost?env=dev` and `flutter.dev#overview` fell back to search; bare domains bypassed `UrlCleaner`. | `lib/features/browser/domain/address_bar_parser.dart` lacked IPv4 octet (`0..255`) and TCP port (`1..65535`) bounds checks and split bare domains only on `/` and `?`, omitting `#`. |
| **B-05** | **WebView Lifecycle & KeepAlive** | Switching tabs or visiting `about:blank` destroyed native `WKWebView` state (losing DOM, scroll, and back/forward history); post-close callbacks risked `StateError` on closed streams; `about:blank` left `_isLoading = true`; private tabs shared macOS cookies. | `lib/features/browser/data/inapp_browser_engine.dart` lacked `InAppWebViewKeepAlive`, emitted onto unguarded broadcast controllers after `dispose()`, lacked `sharedCookiesEnabled: !isPrivate`, and raced `_pendingUrl` against `initialUrlRequest`. |
| **B-06** | **macOS `WKWebView` `setSettings` Race** | Every `loadUrl()` and zoom change tore down `WKContentRuleList` mid-navigation and wiped cookies mid-session in private tabs. | In `flutter_inappwebview_macos`, `setSettings` calls `removeAllContentRuleLists()` + async `compileContentRuleList` whenever `contentBlockers != nil` and runs `clearCache()` whenever `clearCache == true`. |
| **B-07** | **macOS `WKWebView` BFCache & Subframe Errors** | `goBack()` / `goForward()` stalled or showed false full-page error screens when returning to complex pages (such as Google Search) with blocked third-party trackers. | WebKit BFCache transitions update `WKWebView.url` via KVO without always firing `didFinish`, while `flutter_inappwebview_macos` constructs `WebResourceRequest` with `isForMainFrame = true` even for blocked third-party tracker subresources (`WebKitErrorDomain` `code=104`). |
| **B-08** | **Multi-Tab Isolation & Tab Bar Hit-Testing** | Background tab redirects overwrote the active tab's address bar; closing an earlier tab (`index < _activeTabIndex`) jumped focus to the wrong tab; clicking near the right edge of an inactive tab closed it; Shield block subscriptions leaked. | `lib/main.dart` used a tab-agnostic state callback and only clamped `_activeTabIndex >= _tabs.length`; `browser_tab_bar.dart` left `AnimatedOpacity(opacity: 0)` pointer-active. |
| **B-09** | **Session Restoration & Home Navigation** | Restored session tabs initialized before Shield settings loaded; active tab index was lost on restart; custom homepage was ignored on fresh startup and lacked a toolbar/menu `Home` control; DB errors were unguarded. | Startup sequencing in `lib/main.dart` and missing `saved_session_active_index` persistence. |
| **B-10** | **Downloads & macOS App Sandbox** | Downloads leaked sockets on failure/cancel, lacked a retry button, and lacked write access to `~/Downloads` under macOS App Sandbox. | Unclosed `HttpClient` in `lib/features/browser/data/download_manager.dart` and missing `com.apple.security.files.downloads.read-write` in macOS entitlements. |

---

## 4. Files Modified & Fixes Implemented

- **`lib/features/browser/domain/hottea_shield_rules.dart`**: Fixed `const href = this.href;` JS syntax error; wired `disabledDomains` (`[d, '*.$d']`) into `ContentBlockerTrigger.unlessDomain` and `getShieldUserScript()`; switched `onShieldBlockedItem` to positive deltas; added `data-hottea-defused="1"` markers and gated body scroll/filter unlocking behind `if (defusedAny)`.
- **`lib/features/browser/domain/url_cleaner.dart`**: Cleared query strings cleanly when all query parameters are trackers, preserved multi-value parameters via `queryParametersAll`, and preserved `#fragment` in `deAmp()`.
- **`lib/core/persistence/local_persistence_repository.dart`**: Fixed `HistoryEntry.sanitizeUrl()` so auth/token-only query strings are completely stripped before SQLite insertion.
- **`lib/features/browser/domain/address_bar_parser.dart`**: Added IPv4 octet (`0..255`) and port (`1..65535`) validation, `localhost` query/fragment support, bare-domain `#fragment` support, `UrlCleaner` integration on bare domains, and malformed HTTP/HTTPS authority rejection.
- **`lib/features/browser/domain/browser_engine.dart`**: Guarded all `MockBrowserEngine` stream emissions and `recordBlockedItem()` against `_disposed`, deduplicated consecutive identical history entries, cleared errors on back/forward, and normalized `about:blank` titles.
- **`lib/features/browser/data/inapp_browser_engine.dart`**: Added `InAppWebViewKeepAlive` + `disposeKeepAlive`; guarded all callbacks/streams against `_disposed`; isolated private tabs (`sharedCookiesEnabled: !isPrivate`, `databaseEnabled: !isPrivate`); avoided tearing down `WKContentRuleList` or clearing private-tab session cache on `loadUrl`/zoom; synchronized WebKit BFCache state on `goBack()`/`goForward()`/`onUpdateVisitedHistory`; filtered third-party content-blocker subresource errors (`code=104`) on macOS; JSON-escaped `findInPage` queries; added renderer crash recovery.
- **`lib/features/browser/data/download_manager.dart`**: Closed `HttpClient` in `finally`, hardened `_sanitizeFilename`, and added `retryDownload(String id)`.
- **`lib/features/browser/presentation/widgets/browser_tab_bar.dart`**, **`browser_toolbar.dart`**, **`browser_collections_views.dart`**, **`settings_and_shield_views.dart`**: Added `IgnorePointer` on hidden tab close buttons, toolbar `Home` button support, download error/retry UI, and automatic page reload on per-site Shield toggles.
- **`lib/main.dart`**: Isolated per-tab state updates (`_onTabStateChanged(tab)`), tracked/cancelled per-tab `blockedCountStream` subscriptions, fixed `_closeTab` active index math, loaded Shield settings prior to session restore, persisted `saved_session_active_index`, normalized custom homepage URLs, added `Go Back` to error recovery, and wrapped SQLite calls in `try/catch`.
- **`macos/Runner/DebugProfile.entitlements`** & **`macos/Runner/Release.entitlements`**: Added `com.apple.security.files.downloads.read-write`.
- **`test/browser_reliability_regression_test.dart`**: Added 16 unit and widget regression tests covering every repaired subsystem.

---

## 5. Live macOS `WKWebView` + SQLite Runtime Verification (12 / 12 Passed)

| Step | Real Browser Check | Observed Runtime Result | Status |
| :---: | :--- | :--- | :---: |
| 1 | **Open Google** | Loaded `https://www.google.com/` (`title="Google"`, `jsHost="www.google.com"`). | PASS |
| 2 | **Perform a search** | Submitted `flutter framework` -> loaded `https://www.google.com/search?q=flutter+framework` (`title="flutter framework - Google Search"`). | PASS |
| 3 | **Open a website** | Submitted bare domain `example.com` -> normalized & loaded `https://example.com/` (`title="Example Domain"`). | PASS |
| 4 | **Navigate backward & forward** | `goBack()` returned to Google Search (`canGoForward == true`); `goForward()` returned to `https://example.com/`. | PASS |
| 5 | **Open multiple tabs** | Opened Tab 2 (`https://www.iana.org/help/example-domains`) alongside Tab 1 (`example.com`). | PASS |
| 6 | **Switch between tabs** | Switched Tab 2 -> Tab 1 -> Tab 2; address bar updated cleanly and `WKWebView` `KeepAlive` preserved back-stack state. | PASS |
| 7 | **Close tabs** | Opened Tab 3 and closed it; active tab (`Tab 2`) remained undisturbed with zero disposed-stream errors. | PASS |
| 8 | **Create a private tab** | Opened a Private Tab (`isPrivate == true`), loaded `https://www.rfc-editor.org`, confirmed zero SQLite history persistence. | PASS |
| 9 | **Add a bookmark** | Bookmarked `https://example.com/`; verified toolbar state and SQLite `bookmarks` row. | PASS |
| 10 | **Open browsing history** | Opened `HistoryListView`; verified 6 non-private visits grouped under `Today` with `rfc-editor.org` excluded. | PASS |
| 11 | **Restart the application** | Terminated Process 1 (`exit(0)`) and spawned Process 2 against the same on-disk SQLite database. | PASS |
| 12 | **Verify session restoration** | Restored `tabs=[example.com, www.iana.org]`, `activeIndex=0`, `bookmarks=1`, and `history=9` with private tab excluded. | PASS |

---

## 6. Remaining Blockers & Next Priority

- **Scope & Shield Parity:** HotTea Shield uses curated content-blocking rules, URL query cleaning, and JS defenses rather than a full C++/Rust EasyList engine, and does not claim complete Brave-level filter list parity.
- **Linux Native Engine:** Linux desktop still requires a dedicated `WebKitGTK` adapter (`flutter_inappwebview` targets macOS, iOS, Android, Web, and Windows `WebView2`).
- **Next Highest-Priority Task:** Execute live runtime verification passes on **iOS (`WKWebView`), Android (`WebView`), and Windows (`WebView2`)**, and persist download metadata in SQLite across application restarts.
