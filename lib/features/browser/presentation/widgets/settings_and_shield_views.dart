import 'package:flutter/material.dart';
import '../../../../core/theme/glass_theme.dart';
import '../../../../core/theme/hottea_logo.dart';
import '../../../ai/domain/ai_gateway.dart';
import '../../domain/browser_tab.dart';
import '../../domain/hottea_shield_rules.dart';
import '../../domain/search_engine.dart';

/// Clean, grouped Settings view without dashboard clutter.
class BrowserSettingsView extends StatelessWidget {
  final ThemeMode currentThemeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final SearchEngine selectedSearchEngine;
  final ValueChanged<SearchEngine> onSearchEngineChanged;
  final TextEditingController homepageController;
  final ValueChanged<String> onSaveHomepage;
  final Uri? activePageUrl;
  final bool restoreSessionEnabled;
  final ValueChanged<bool> onToggleRestoreSession;
  final HotTeaShieldConfig shieldConfig;
  final ValueChanged<HotTeaShieldConfig> onUpdateShieldConfig;
  final VoidCallback onClearCache;
  final VoidCallback onClearHistory;
  final VoidCallback onOpenPrivacyGuarantees;
  final VoidCallback onOpenAiAssistant;
  final AiGateway aiGateway;
  final TextEditingController aiBaseUrlController;
  final TextEditingController aiModelController;
  final TextEditingController aiApiKeyController;
  final bool isAiApiKeyObscured;
  final VoidCallback onToggleAiKeyObscured;
  final ValueChanged<String> onSelectAiProvider;
  final VoidCallback onSaveAiSettings;

  const BrowserSettingsView({
    super.key,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    required this.selectedSearchEngine,
    required this.onSearchEngineChanged,
    required this.homepageController,
    required this.onSaveHomepage,
    required this.activePageUrl,
    required this.restoreSessionEnabled,
    required this.onToggleRestoreSession,
    required this.shieldConfig,
    required this.onUpdateShieldConfig,
    required this.onClearCache,
    required this.onClearHistory,
    required this.onOpenPrivacyGuarantees,
    required this.onOpenAiAssistant,
    required this.aiGateway,
    required this.aiBaseUrlController,
    required this.aiModelController,
    required this.aiApiKeyController,
    required this.isAiApiKeyObscured,
    required this.onToggleAiKeyObscured,
    required this.onSelectAiProvider,
    required this.onSaveAiSettings,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);

    return ColoredBox(
      color: palette.background,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionTitle('Appearance', palette),
          _GroupedSurface(
            palette: palette,
            child: RadioGroup<ThemeMode>(
              groupValue: currentThemeMode,
              onChanged: (val) {
                if (val != null) onThemeModeChanged(val);
              },
              child: Column(
                children: [
                  _buildThemeTile(palette, ThemeMode.light, 'Light'),
                  Divider(height: 1, color: palette.border),
                  _buildThemeTile(palette, ThemeMode.dark, 'Dark'),
                  Divider(height: 1, color: palette.border),
                  _buildThemeTile(palette, ThemeMode.system, 'System'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          _SectionTitle('Search Engine', palette),
          _GroupedSurface(
            palette: palette,
            child: RadioGroup<String>(
              groupValue: selectedSearchEngine.id,
              onChanged: (val) {
                if (val != null) {
                  onSearchEngineChanged(SearchEngineRegistry.getById(val));
                }
              },
              child: Column(
                children: [
                  for (int i = 0; i < SearchEngineRegistry.availableEngines.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: palette.border),
                    RadioListTile<String>(
                      dense: true,
                      value: SearchEngineRegistry.availableEngines[i].id,
                      activeColor: palette.accent,
                      title: Text(
                        SearchEngineRegistry.availableEngines[i].name,
                        style: TextStyle(fontSize: 13, color: palette.textPrimary),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          _SectionTitle('Startup & Homepage', palette),
          _GroupedSurface(
            palette: palette,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: homepageController,
                        style: TextStyle(fontSize: 13, color: palette.textPrimary),
                        decoration: _cleanFieldDecoration(
                          palette,
                          labelText: 'Homepage URL',
                          hintText: 'about:blank',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.end,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            onPressed: () {
                              homepageController.text = 'about:blank';
                              onSaveHomepage('about:blank');
                            },
                            child: Text(
                              'Use Start Page',
                              style: TextStyle(fontSize: 12, color: palette.textSecondary),
                            ),
                          ),
                          if (activePageUrl != null && activePageUrl!.scheme != 'about')
                            TextButton(
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                              onPressed: () {
                                final cur = activePageUrl.toString();
                                homepageController.text = cur;
                                onSaveHomepage(cur);
                              },
                              child: Text(
                                'Use Current Page',
                                style: TextStyle(fontSize: 12, color: palette.textSecondary),
                              ),
                            ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: palette.accent,
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                            onPressed: () => onSaveHomepage(homepageController.text),
                            child: const Text('Save', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: palette.border),
                SwitchListTile(
                  dense: true,
                  activeThumbColor: palette.accent,
                  value: restoreSessionEnabled,
                  onChanged: onToggleRestoreSession,
                  title: Text(
                    'Restore Open Tabs on Launch',
                    style: TextStyle(fontSize: 13, color: palette.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _SectionTitle('Privacy & Shield', palette),
          _GroupedSurface(
            palette: palette,
            child: Column(
              children: [
                SwitchListTile(
                  dense: true,
                  activeThumbColor: palette.accent,
                  value: shieldConfig.shieldEnabled,
                  onChanged: (val) =>
                      onUpdateShieldConfig(shieldConfig.copyWith(shieldEnabled: val)),
                  title: Text(
                    'HotTea Shield',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                Divider(height: 1, color: palette.border),
                SwitchListTile(
                  dense: true,
                  activeThumbColor: palette.accent,
                  value: shieldConfig.blockAdsAndTrackers,
                  onChanged: shieldConfig.shieldEnabled
                      ? (val) => onUpdateShieldConfig(
                            shieldConfig.copyWith(blockAdsAndTrackers: val),
                          )
                      : null,
                  title: Text(
                    'Block Ads & Trackers',
                    style: TextStyle(fontSize: 13, color: palette.textPrimary),
                  ),
                ),
                Divider(height: 1, color: palette.border),
                SwitchListTile(
                  dense: true,
                  activeThumbColor: palette.accent,
                  value: shieldConfig.blockThirdPartyCookies,
                  onChanged: shieldConfig.shieldEnabled
                      ? (val) => onUpdateShieldConfig(
                            shieldConfig.copyWith(blockThirdPartyCookies: val),
                          )
                      : null,
                  title: Text(
                    'Block Third-Party Cookies',
                    style: TextStyle(fontSize: 13, color: palette.textPrimary),
                  ),
                ),
                Divider(height: 1, color: palette.border),
                SwitchListTile(
                  dense: true,
                  activeThumbColor: palette.accent,
                  value: shieldConfig.keepNavigationsInSameTab,
                  onChanged: shieldConfig.shieldEnabled
                      ? (val) => onUpdateShieldConfig(
                            shieldConfig.copyWith(keepNavigationsInSameTab: val),
                          )
                      : null,
                  title: Text(
                    'Keep Redirects in Active Tab',
                    style: TextStyle(fontSize: 13, color: palette.textPrimary),
                  ),
                ),
                Divider(height: 1, color: palette.border),
                SwitchListTile(
                  dense: true,
                  activeThumbColor: palette.accent,
                  value: shieldConfig.autoDismissCookieWalls,
                  onChanged: shieldConfig.shieldEnabled
                      ? (val) => onUpdateShieldConfig(
                            shieldConfig.copyWith(autoDismissCookieWalls: val),
                          )
                      : null,
                  title: Text(
                    'Hide Cookie Banners',
                    style: TextStyle(fontSize: 13, color: palette.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _SectionTitle('Browsing Data', palette),
          _GroupedSurface(
            palette: palette,
            child: Column(
              children: [
                ListTile(
                  dense: true,
                  title: Text(
                    'Clear Browser Cache',
                    style: TextStyle(fontSize: 13, color: palette.textPrimary),
                  ),
                  trailing: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimary,
                      side: BorderSide(color: palette.border),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onClearCache,
                    child: const Text('Clear', style: TextStyle(fontSize: 12)),
                  ),
                ),
                Divider(height: 1, color: palette.border),
                ListTile(
                  dense: true,
                  title: Text(
                    'Clear Browsing History',
                    style: TextStyle(fontSize: 13, color: palette.textPrimary),
                  ),
                  trailing: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.danger,
                      side: BorderSide(color: palette.danger.withAlpha(120)),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onClearHistory,
                    child: const Text('Clear All', style: TextStyle(fontSize: 12)),
                  ),
                ),
                Divider(height: 1, color: palette.border),
                ListTile(
                  dense: true,
                  onTap: onOpenPrivacyGuarantees,
                  title: Text(
                    'Privacy Guarantees',
                    style: TextStyle(fontSize: 13, color: palette.textPrimary),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _SectionTitle('Optional AI Integration', palette),
          _GroupedSurface(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  dense: true,
                  onTap: onOpenAiAssistant,
                  title: Text(
                    'Open AI Assistant',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Optional query tool with explicit transmission consent',
                    style: TextStyle(fontSize: 11.5, color: palette.textMuted),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: palette.textMuted,
                  ),
                ),
                Divider(height: 1, color: palette.border),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: aiGateway.availableProviders.map((p) {
                          final isSelected = p.id == aiGateway.activeConfig.id;
                          final cap = aiGateway.getCapability(p.id);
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
                            backgroundColor: palette.background,
                            side: BorderSide(
                              color: isSelected ? palette.accent : palette.border,
                            ),
                            onSelected: (val) {
                              if (val) onSelectAiProvider(p.id);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: aiBaseUrlController,
                        style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                        decoration: _cleanFieldDecoration(
                          palette,
                          labelText: 'Endpoint URL',
                          hintText: 'https://api.openai.com/v1',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: aiModelController,
                        style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                        decoration: _cleanFieldDecoration(
                          palette,
                          labelText: 'Model',
                          hintText: 'gpt-4o-mini',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: aiApiKeyController,
                        obscureText: isAiApiKeyObscured,
                        style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                        decoration: _cleanFieldDecoration(
                          palette,
                          labelText: 'API Key',
                          hintText: 'sk-...',
                          suffixIcon: IconButton(
                            icon: Icon(
                              isAiApiKeyObscured
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 16,
                              color: palette.textSecondary,
                            ),
                            onPressed: onToggleAiKeyObscured,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accent,
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                          onPressed: onSaveAiSettings,
                          child: const Text('Save Provider', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _SectionTitle('About', palette),
          _GroupedSurface(
            palette: palette,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const HotTeaLogo(size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'HotTea Browser',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Version 1.1',
                          style: TextStyle(fontSize: 12, color: palette.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeTile(BrowserPalette palette, ThemeMode value, String label) {
    return RadioListTile<ThemeMode>(
      dense: true,
      value: value,
      activeColor: palette.accent,
      title: Text(
        label,
        style: TextStyle(fontSize: 13, color: palette.textPrimary),
      ),
    );
  }

  InputDecoration _cleanFieldDecoration(
    BrowserPalette palette, {
    required String labelText,
    required String hintText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      labelStyle: TextStyle(fontSize: 12, color: palette.textSecondary),
      hintText: hintText,
      hintStyle: TextStyle(fontSize: 12, color: palette.textMuted),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: palette.background,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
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
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final BrowserPalette palette;

  const _SectionTitle(this.text, this.palette);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: palette.textSecondary,
        ),
      ),
    );
  }
}

class _GroupedSurface extends StatelessWidget {
  final BrowserPalette palette;
  final Widget child;

  const _GroupedSurface({required this.palette, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// Shows a clean, minimal About HotTea dialog.
void showAboutHotTeaDialog(BuildContext context, {required VoidCallback onOpenPrivacy}) {
  final palette = GlassTheme.of(context);
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          const HotTeaLogo(size: 22),
          const SizedBox(width: 10),
          Text(
            'About HotTea',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HotTea Browser · Version 1.1',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Clean, privacy-respecting web browser with local SQLite storage and tracker isolation.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: palette.textSecondary,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            onOpenPrivacy();
          },
          child: Text('Privacy Guarantees', style: TextStyle(color: palette.textSecondary)),
        ),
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

/// Shows a clean Site Information & HotTea Shield sheet without metric-card clutter.
void showSiteShieldSheet({
  required BuildContext context,
  required BrowserTab activeTab,
  required HotTeaShieldConfig shieldConfig,
  required ValueChanged<HotTeaShieldConfig> onUpdateConfig,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      var currentConfig = shieldConfig;
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final palette = GlassTheme.of(context);
          final url = activeTab.currentUrl;
          final host = url?.host ?? '';
          final displayHost = host.isNotEmpty ? host : 'Current Page';
          final isHttps = url?.scheme == 'https';
          final isSiteProtected = currentConfig.isShieldEnabledForHost(host);
          final blockedCount = activeTab.blockedCount;

          void applyConfig(HotTeaShieldConfig next, {bool reload = false}) {
            currentConfig = next;
            onUpdateConfig(next);
            if (reload) activeTab.reload();
            setSheetState(() {});
          }

          return Center(
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                  border: Border(top: BorderSide(color: palette.border)),
                ),
                child: SafeArea(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isHttps ? Icons.lock_outline_rounded : Icons.info_outline_rounded,
                              size: 18,
                              color: palette.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayHost,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    host.isEmpty
                                        ? 'Local browser page'
                                        : (isHttps
                                            ? 'Connection is secure (HTTPS)'
                                            : 'Connection is not encrypted'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.close_rounded, size: 18, color: palette.textMuted),
                              onPressed: () => Navigator.pop(ctx),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Divider(height: 1, color: palette.border),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeThumbColor: palette.accent,
                          value: isSiteProtected,
                          onChanged: (val) {
                            final disabled = Set<String>.from(currentConfig.disabledDomains);
                            if (val) {
                              if (host.isNotEmpty) disabled.remove(host.toLowerCase());
                            } else {
                              if (host.isNotEmpty) disabled.add(host.toLowerCase());
                            }
                            applyConfig(
                              currentConfig.copyWith(
                                shieldEnabled: true,
                                disabledDomains: disabled,
                              ),
                              reload: true,
                            );
                          },
                          title: Text(
                            'HotTea Shield for this site',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: palette.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            isSiteProtected
                                ? (blockedCount > 0
                                    ? '$blockedCount trackers blocked on this page'
                                    : 'Protections active')
                                : 'Protections paused for this site',
                            style: TextStyle(fontSize: 11.5, color: palette.textMuted),
                          ),
                        ),
                        Divider(height: 1, color: palette.border),
                        _ShieldToggleTile(
                          palette: palette,
                          title: 'Ad & Tracker Blocking',
                          value: currentConfig.blockAdsAndTrackers && isSiteProtected,
                          onChanged: isSiteProtected
                              ? (v) => applyConfig(
                                    currentConfig.copyWith(blockAdsAndTrackers: v),
                                    reload: true,
                                  )
                              : null,
                        ),
                        _ShieldToggleTile(
                          palette: palette,
                          title: 'Third-Party Cookie Blocking',
                          value: currentConfig.blockThirdPartyCookies && isSiteProtected,
                          onChanged: isSiteProtected
                              ? (v) => applyConfig(
                                    currentConfig.copyWith(blockThirdPartyCookies: v),
                                    reload: true,
                                  )
                              : null,
                        ),
                        _ShieldToggleTile(
                          palette: palette,
                          title: 'Fingerprinting Protection',
                          value: currentConfig.blockFingerprinting && isSiteProtected,
                          onChanged: isSiteProtected
                              ? (v) => applyConfig(
                                    currentConfig.copyWith(blockFingerprinting: v),
                                    reload: true,
                                  )
                              : null,
                        ),
                        _ShieldToggleTile(
                          palette: palette,
                          title: 'Strip Tracking Parameters',
                          value: currentConfig.cleanUrls && isSiteProtected,
                          onChanged: isSiteProtected
                              ? (v) => applyConfig(currentConfig.copyWith(cleanUrls: v))
                              : null,
                        ),
                        _ShieldToggleTile(
                          palette: palette,
                          title: 'Block JavaScript',
                          value: currentConfig.blockScripts && isSiteProtected,
                          onChanged: isSiteProtected
                              ? (v) => applyConfig(
                                    currentConfig.copyWith(blockScripts: v),
                                    reload: true,
                                  )
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

class _ShieldToggleTile extends StatelessWidget {
  final BrowserPalette palette;
  final String title;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _ShieldToggleTile({
    required this.palette,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      activeThumbColor: palette.accent,
      title: Text(
        title,
        style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}
