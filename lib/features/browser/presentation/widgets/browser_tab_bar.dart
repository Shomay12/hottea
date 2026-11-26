import 'package:flutter/material.dart';
import '../../../../core/theme/glass_components.dart';
import '../../../../core/theme/glass_theme.dart';
import '../../../../core/theme/hottea_logo.dart';
import '../../domain/browser_tab.dart';
import 'site_favicon.dart';

/// Row 1 of the desktop browser layout: Minimal glassmorphic tab bar.
class BrowserTabBar extends StatelessWidget {
  final List<BrowserTab> tabs;
  final int activeTabIndex;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<int> onCloseTab;
  final VoidCallback onNewTab;

  const BrowserTabBar({
    super.key,
    required this.tabs,
    required this.activeTabIndex,
    required this.onSelectTab,
    required this.onCloseTab,
    required this.onNewTab,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);

    return GlassToolbar(
      height: 38,
      color: palette.tabBarGlass,
      borderBottom: false,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          const HotTeaBrandBadge(logoSize: 15, fontSize: 12.5),
          const SizedBox(width: 8),
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: tabs.length,
              itemBuilder: (context, index) {
                final tab = tabs[index];
                final isActive = index == activeTabIndex;
                final showTrailingDivider = !isActive &&
                    index < tabs.length - 1 &&
                    (index + 1) != activeTabIndex;

                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: _DesktopTabItem(
                        tab: tab,
                        isActive: isActive,
                        onTap: () => onSelectTab(index),
                        onClose: () => onCloseTab(index),
                      ),
                    ),
                    if (showTrailingDivider)
                      Container(
                        width: 1,
                        height: 14,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        color: palette.border,
                      )
                    else
                      const SizedBox(width: 3),
                  ],
                );
              },
            ),
          ),
          const SizedBox(width: 4),
          GlassIconButton(
            size: 28,
            iconSize: 17,
            tooltip: 'New Tab',
            icon: const Icon(Icons.add_rounded),
            onPressed: onNewTab,
          ),
        ],
      ),
    );
  }
}

class _DesktopTabItem extends StatefulWidget {
  final BrowserTab tab;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _DesktopTabItem({
    required this.tab,
    required this.isActive,
    required this.onTap,
    required this.onClose,
  });

  @override
  State<_DesktopTabItem> createState() => _DesktopTabItemState();
}

class _DesktopTabItemState extends State<_DesktopTabItem> {
  bool _isHovered = false;

  String get _displayTitle {
    final raw = widget.tab.currentTitle.trim();
    final url = widget.tab.currentUrl;
    if (url == null || url.scheme == 'about' || url.toString().isEmpty) {
      return widget.tab.isPrivate ? 'Private Tab' : 'New Tab';
    }
    if (raw.isNotEmpty && raw != 'about:blank' && raw != 'HotTea Home') {
      return raw;
    }
    if (url.host.isNotEmpty) {
      return url.host;
    }
    return widget.tab.isPrivate ? 'Private Tab' : 'New Tab';
  }

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    final isActive = widget.isActive;
    final isPrivate = widget.tab.isPrivate;

    final bgColor = isActive
        ? palette.surface
        : (_isHovered ? palette.hoverOverlay : Colors.transparent);

    final borderColor = isActive
        ? (isPrivate ? palette.privateAccent.withAlpha(100) : palette.border)
        : Colors.transparent;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTertiaryTapUp: (_) => widget.onClose(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(GlassTheme.radiusSm),
            child: AnimatedContainer(
              duration: GlassTheme.animFast,
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minWidth: 108, maxWidth: 205),
              padding: const EdgeInsets.only(left: 10, right: 6),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(GlassTheme.radiusSm),
                border: Border.all(color: borderColor, width: 1.0),
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: palette.shadowColor,
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.tab.isLoading)
                    SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isPrivate ? palette.privateAccent : palette.accent,
                        ),
                      ),
                    )
                  else
                    SiteFavicon(
                      url: widget.tab.currentUrl,
                      isPrivate: isPrivate,
                      size: 14,
                      isActive: isActive,
                    ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      _displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isActive ? FontWeight.w500 : FontWeight.w400,
                        color: isActive ? palette.textPrimary : palette.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IgnorePointer(
                    ignoring: !(isActive || _isHovered),
                    child: AnimatedOpacity(
                      duration: GlassTheme.animFast,
                      opacity: (isActive || _isHovered) ? 1.0 : 0.0,
                      child: InkWell(
                        onTap: widget.onClose,
                        borderRadius: BorderRadius.circular(4),
                        child: Tooltip(
                          message: 'Close Tab',
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: Icon(
                              Icons.close,
                              size: 13,
                              color: isActive ? palette.textSecondary : palette.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
