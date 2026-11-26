import 'package:flutter/material.dart';
import '../../../../core/theme/glass_components.dart';
import '../../../../core/theme/glass_theme.dart';
import '../../domain/browser_tab.dart';
import 'site_favicon.dart';

/// Clean mobile tab overview switcher with selective glassmorphic controls.
class MobileTabOverview extends StatelessWidget {
  final List<BrowserTab> tabs;
  final int activeTabIndex;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<int> onCloseTab;
  final VoidCallback onNewTab;
  final VoidCallback onNewPrivateTab;
  final VoidCallback onDone;

  const MobileTabOverview({
    super.key,
    required this.tabs,
    required this.activeTabIndex,
    required this.onSelectTab,
    required this.onCloseTab,
    required this.onNewTab,
    required this.onNewPrivateTab,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);

    return ColoredBox(
      color: palette.background,
      child: Column(
        children: [
          GlassToolbar(
            height: 48,
            color: palette.toolbarGlass,
            borderBottom: true,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  'Tabs (${tabs.length})',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onDone,
                  child: Text(
                    'Done',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: palette.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final crossAxisCount = constraints.maxWidth >= 560 ? 3 : 2;
                return GridView.builder(
                  padding: const EdgeInsets.all(14),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.15,
                  ),
                  itemCount: tabs.length,
                  itemBuilder: (context, index) {
                    final tab = tabs[index];
                    final isActive = index == activeTabIndex;
                    final isPrivate = tab.isPrivate;

                    final borderColor = isPrivate
                        ? palette.privateAccent
                        : (isActive ? palette.accent : palette.border);

                    final title = (tab.currentUrl == null ||
                            tab.currentUrl!.scheme == 'about' ||
                            tab.currentTitle.trim().isEmpty ||
                            tab.currentTitle == 'HotTea Home')
                        ? (isPrivate ? 'Private Tab' : 'Start Page')
                        : tab.currentTitle;

                    final subtitle = tab.currentUrl?.host.isNotEmpty == true
                        ? tab.currentUrl!.host
                        : (isPrivate ? 'Private Browsing' : 'Start Page');

                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => onSelectTab(index),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: borderColor,
                              width: isActive ? 1.5 : 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: palette.shadowColor,
                                blurRadius: 6,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  SiteFavicon(
                                    url: tab.currentUrl,
                                    isPrivate: isPrivate,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                                        color: palette.textPrimary,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => onCloseTab(index),
                                    borderRadius: BorderRadius.circular(4),
                                    child: Padding(
                                      padding: const EdgeInsets.all(2),
                                      child: Icon(
                                        Icons.close,
                                        size: 16,
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          GlassToolbar(
            height: 50,
            color: palette.toolbarGlass,
            borderTop: true,
            borderBottom: false,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.shield_outlined, size: 20, color: palette.privateAccent),
                  tooltip: 'New Private Tab',
                  onPressed: onNewPrivateTab,
                ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: palette.textPrimary,
                    backgroundColor: palette.surface,
                    side: BorderSide(color: palette.border),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: Icon(Icons.add_rounded, size: 17, color: palette.accent),
                  label: const Text(
                    'New Tab',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  onPressed: onNewTab,
                ),
                const Spacer(),
                TextButton(
                  onPressed: onDone,
                  child: Text(
                    'Done',
                    style: TextStyle(fontSize: 13.5, color: palette.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
