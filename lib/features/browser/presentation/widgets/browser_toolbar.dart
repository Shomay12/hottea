import 'package:flutter/material.dart';
import '../../../../core/theme/glass_components.dart';
import '../../../../core/theme/glass_theme.dart';
import '../../domain/browser_tab.dart';

/// Secondary actions exposed from the minimal browser menu.
enum BrowserMenuAction {
  newTab,
  newPrivateTab,
  bookmarks,
  history,
  downloads,
  findInPage,
  researchNotes,
  settings,
  about,
}

/// Row 2 of the desktop browser layout: Minimal glassmorphic navigation toolbar.
///
/// Contains strictly:
/// 1. Back button
/// 2. Forward button
/// 3. Reload / stop button
/// 4. Wide address & search bar
/// 5. Bookmark button
/// 6. Minimal browser menu
class BrowserNavigationToolbar extends StatelessWidget {
  final BrowserTab activeTab;
  final TextEditingController urlController;
  final FocusNode urlFocusNode;
  final bool isCurrentUrlBookmarked;
  final bool isShieldProtected;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onToggleBookmark;
  final VoidCallback onOpenSiteInfo;
  final ValueChanged<BrowserMenuAction> onMenuAction;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onResetZoom;
  final VoidCallback? onNavigateHome;

  const BrowserNavigationToolbar({
    super.key,
    required this.activeTab,
    required this.urlController,
    required this.urlFocusNode,
    required this.isCurrentUrlBookmarked,
    required this.isShieldProtected,
    required this.onSubmitted,
    required this.onToggleBookmark,
    required this.onOpenSiteInfo,
    required this.onMenuAction,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onResetZoom,
    this.onNavigateHome,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);

    return GlassToolbar(
      height: 44,
      color: palette.toolbarGlass,
      borderTop: true,
      borderBottom: true,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          GlassIconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: activeTab.canGoBack ? () => activeTab.goBack() : null,
          ),
          const SizedBox(width: 2),
          GlassIconButton(
            tooltip: 'Forward',
            icon: const Icon(Icons.arrow_forward_rounded),
            onPressed: activeTab.canGoForward ? () => activeTab.goForward() : null,
          ),
          const SizedBox(width: 2),
          GlassIconButton(
            tooltip: activeTab.isLoading ? 'Stop' : 'Reload',
            icon: Icon(
              activeTab.isLoading ? Icons.close_rounded : Icons.refresh_rounded,
            ),
            onPressed: () {
              if (activeTab.isLoading) {
                activeTab.stopLoading();
              } else {
                activeTab.reload();
              }
            },
          ),
          if (onNavigateHome != null) ...[
            const SizedBox(width: 2),
            GlassIconButton(
              tooltip: 'Home',
              icon: const Icon(Icons.home_outlined),
              onPressed: onNavigateHome,
            ),
          ],
          const SizedBox(width: 8),
          Expanded(
            child: BrowserAddressBar(
              controller: urlController,
              focusNode: urlFocusNode,
              currentUrl: activeTab.currentUrl,
              isPrivate: activeTab.isPrivate,
              isShieldProtected: isShieldProtected,
              zoomLevel: activeTab.zoomLevel,
              onSubmitted: onSubmitted,
              onOpenSiteInfo: onOpenSiteInfo,
              onResetZoom: onResetZoom,
            ),
          ),
          const SizedBox(width: 8),
          GlassIconButton(
            tooltip: isCurrentUrlBookmarked ? 'Remove Bookmark' : 'Bookmark Page',
            isActive: isCurrentUrlBookmarked,
            icon: Icon(
              isCurrentUrlBookmarked ? Icons.bookmark : Icons.bookmark_border_rounded,
            ),
            onPressed: onToggleBookmark,
          ),
          const SizedBox(width: 2),
          _BrowserPopupMenu(
            zoomLevel: activeTab.zoomLevel,
            onSelected: onMenuAction,
            onZoomIn: onZoomIn,
            onZoomOut: onZoomOut,
            onResetZoom: onResetZoom,
          ),
        ],
      ),
    );
  }
}

/// Wide, clean rounded-rectangular address & search input bar.
class BrowserAddressBar extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final Uri? currentUrl;
  final bool isPrivate;
  final bool isShieldProtected;
  final double zoomLevel;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onOpenSiteInfo;
  final VoidCallback? onResetZoom;
  final double height;

  const BrowserAddressBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.currentUrl,
    required this.isPrivate,
    required this.isShieldProtected,
    this.zoomLevel = 1.0,
    required this.onSubmitted,
    required this.onOpenSiteInfo,
    this.onResetZoom,
    this.height = 33.0,
  });

  @override
  State<BrowserAddressBar> createState() => _BrowserAddressBarState();
}

class _BrowserAddressBarState extends State<BrowserAddressBar> {
  bool _wasFocused = false;

  @override
  void initState() {
    super.initState();
    _wasFocused = widget.focusNode.hasFocus;
    widget.focusNode.addListener(_handleFocusChange);
    widget.controller.addListener(_handleTextChange);
  }

  @override
  void didUpdateWidget(covariant BrowserAddressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_handleFocusChange);
      widget.focusNode.addListener(_handleFocusChange);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChange);
      widget.controller.addListener(_handleTextChange);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocusChange);
    widget.controller.removeListener(_handleTextChange);
    super.dispose();
  }

  void _handleFocusChange() {
    final hasFocus = widget.focusNode.hasFocus;
    if (hasFocus && !_wasFocused && widget.controller.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.focusNode.hasFocus) {
          widget.controller.selection = TextSelection(
            baseOffset: 0,
            extentOffset: widget.controller.text.length,
          );
        }
      });
    }
    _wasFocused = hasFocus;
    if (mounted) setState(() {});
  }

  void _handleTextChange() {
    if (mounted && widget.focusNode.hasFocus) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    final isFocused = widget.focusNode.hasFocus;
    final url = widget.currentUrl;
    final isBlank = url == null || url.scheme == 'about' || url.toString().isEmpty;

    final borderColor = isFocused
        ? (widget.isPrivate ? palette.privateAccent : palette.accent)
        : (widget.isPrivate ? palette.privateAccent.withAlpha(90) : palette.border);

    return AnimatedContainer(
      duration: GlassTheme.animFast,
      curve: Curves.easeOutCubic,
      height: widget.height,
      decoration: BoxDecoration(
        color: isFocused ? palette.addressBarFocusedBg : palette.addressBarBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: borderColor,
          width: isFocused ? 1.2 : 1.0,
        ),
        boxShadow: isFocused
            ? [
                BoxShadow(
                  color: widget.isPrivate ? palette.privateSoft : palette.accentSoft,
                  blurRadius: 0,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          _buildLeadingSecurityIcon(palette, isBlank),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focusNode,
              onSubmitted: widget.onSubmitted,
              textInputAction: TextInputAction.go,
              autocorrect: false,
              enableSuggestions: false,
              style: TextStyle(
                fontSize: 13,
                color: palette.textPrimary,
                fontWeight: FontWeight.w400,
              ),
              decoration: InputDecoration(
                hintText: 'Search or enter address',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: palette.textMuted,
                  fontWeight: FontWeight.w400,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 7),
              ),
            ),
          ),
          if ((widget.zoomLevel - 1.0).abs() > 0.01 && widget.onResetZoom != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: InkWell(
                onTap: widget.onResetZoom,
                borderRadius: BorderRadius.circular(5),
                child: Tooltip(
                  message: 'Reset Zoom',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: palette.surfaceSubtle,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      '${(widget.zoomLevel * 100).round()}%',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (isFocused && widget.controller.text.isNotEmpty)
            InkWell(
              onTap: () => widget.controller.clear(),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Icon(
                  Icons.cancel_rounded,
                  size: 15,
                  color: palette.textMuted,
                ),
              ),
            )
          else
            const SizedBox(width: 10),
        ],
      ),
    );
  }

  Widget _buildLeadingSecurityIcon(BrowserPalette palette, bool isBlank) {
    if (widget.isPrivate) {
      return Tooltip(
        message: 'Private Browsing · Site Protections',
        child: InkWell(
          onTap: widget.onOpenSiteInfo,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            child: Icon(
              Icons.shield,
              size: 14,
              color: palette.privateAccent,
            ),
          ),
        ),
      );
    }

    if (isBlank) {
      return GestureDetector(
        onTap: () => widget.focusNode.requestFocus(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          child: Icon(
            Icons.search_rounded,
            size: 15,
            color: palette.textMuted,
          ),
        ),
      );
    }

    final isHttps = widget.currentUrl?.scheme == 'https';
    return Tooltip(
      message: widget.isShieldProtected
          ? 'Site Information · Shield Active'
          : 'Site Information · Shield Paused',
      child: InkWell(
        onTap: widget.onOpenSiteInfo,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          child: Icon(
            isHttps ? Icons.lock_outline_rounded : Icons.info_outline_rounded,
            size: 14,
            color: widget.isShieldProtected ? palette.textSecondary : palette.textMuted,
          ),
        ),
      ),
    );
  }
}

class _BrowserPopupMenu extends StatelessWidget {
  final double zoomLevel;
  final ValueChanged<BrowserMenuAction> onSelected;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onResetZoom;

  const _BrowserPopupMenu({
    required this.zoomLevel,
    required this.onSelected,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onResetZoom,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    var localZoom = zoomLevel;

    return PopupMenuButton<BrowserMenuAction>(
      tooltip: 'Browser Menu',
      position: PopupMenuPosition.under,
      offset: const Offset(0, 4),
      constraints: const BoxConstraints(minWidth: 232, maxWidth: 252),
      onSelected: onSelected,
      itemBuilder: (context) => [
        _buildItem(palette, BrowserMenuAction.newTab, Icons.add_rounded, 'New Tab', '⌘T'),
        _buildItem(
          palette,
          BrowserMenuAction.newPrivateTab,
          Icons.shield_outlined,
          'New Private Tab',
          '⇧⌘N',
        ),
        const PopupMenuDivider(height: 9),
        _buildItem(palette, BrowserMenuAction.bookmarks, Icons.bookmarks_outlined, 'Bookmarks'),
        _buildItem(palette, BrowserMenuAction.history, Icons.history_rounded, 'History'),
        _buildItem(palette, BrowserMenuAction.downloads, Icons.download_outlined, 'Downloads'),
        const PopupMenuDivider(height: 9),
        _buildItem(palette, BrowserMenuAction.findInPage, Icons.search_rounded, 'Find in Page', '⌘F'),
        PopupMenuItem<BrowserMenuAction>(
          enabled: false,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: StatefulBuilder(
            builder: (ctx, setMenuState) {
              return Row(
                children: [
                  Icon(Icons.zoom_in_outlined, size: 16, color: palette.textSecondary),
                  const SizedBox(width: 10),
                  Text(
                    'Zoom',
                    style: TextStyle(fontSize: 13, color: palette.textPrimary),
                  ),
                  const Spacer(),
                  _ZoomStepButton(
                    icon: Icons.remove_rounded,
                    onTap: () {
                      onZoomOut();
                      setMenuState(() {
                        localZoom = (localZoom * 0.8).clamp(0.25, 5.0);
                      });
                    },
                  ),
                  InkWell(
                    onTap: () {
                      onResetZoom();
                      setMenuState(() => localZoom = 1.0);
                    },
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Text(
                        '${(localZoom * 100).round()}%',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  _ZoomStepButton(
                    icon: Icons.add_rounded,
                    onTap: () {
                      onZoomIn();
                      setMenuState(() {
                        localZoom = (localZoom * 1.25).clamp(0.25, 5.0);
                      });
                    },
                  ),
                ],
              );
            },
          ),
        ),
        const PopupMenuDivider(height: 9),
        _buildItem(
          palette,
          BrowserMenuAction.researchNotes,
          Icons.note_outlined,
          'Research Notes',
        ),
        _buildItem(palette, BrowserMenuAction.settings, Icons.settings_outlined, 'Settings'),
        _buildItem(palette, BrowserMenuAction.about, Icons.info_outline_rounded, 'About HotTea'),
      ],
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(GlassTheme.radiusSm),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.more_horiz_rounded,
          size: 19,
          color: palette.textSecondary,
        ),
      ),
    );
  }

  PopupMenuItem<BrowserMenuAction> _buildItem(
    BrowserPalette palette,
    BrowserMenuAction value,
    IconData icon,
    String label, [
    String? shortcut,
  ]) {
    return PopupMenuItem<BrowserMenuAction>(
      value: value,
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Icon(icon, size: 16, color: palette.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: palette.textPrimary,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          if (shortcut != null)
            Text(
              shortcut,
              style: TextStyle(
                fontSize: 11.5,
                color: palette.textMuted,
              ),
            ),
        ],
      ),
    );
  }
}

class _ZoomStepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ZoomStepButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: palette.surfaceSubtle,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: palette.border),
        ),
        child: Icon(icon, size: 13, color: palette.textPrimary),
      ),
    );
  }
}

/// Compact top address bar for mobile devices.
class MobileAddressToolbar extends StatelessWidget {
  final BrowserTab activeTab;
  final TextEditingController urlController;
  final FocusNode urlFocusNode;
  final bool isShieldProtected;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onOpenSiteInfo;

  const MobileAddressToolbar({
    super.key,
    required this.activeTab,
    required this.urlController,
    required this.urlFocusNode,
    required this.isShieldProtected,
    required this.onSubmitted,
    required this.onOpenSiteInfo,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    final topPadding = MediaQuery.paddingOf(context).top;

    return GlassToolbar(
      height: topPadding + 50 + (activeTab.isLoading ? 2 : 0),
      color: palette.toolbarGlass,
      borderBottom: true,
      padding: EdgeInsets.only(top: topPadding + 6, left: 12, right: 8, bottom: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: BrowserAddressBar(
                  height: 36,
                  controller: urlController,
                  focusNode: urlFocusNode,
                  currentUrl: activeTab.currentUrl,
                  isPrivate: activeTab.isPrivate,
                  isShieldProtected: isShieldProtected,
                  onSubmitted: onSubmitted,
                  onOpenSiteInfo: onOpenSiteInfo,
                ),
              ),
              const SizedBox(width: 4),
              GlassIconButton(
                size: 34,
                iconSize: 18,
                tooltip: activeTab.isLoading ? 'Stop' : 'Reload',
                icon: Icon(
                  activeTab.isLoading ? Icons.close_rounded : Icons.refresh_rounded,
                ),
                onPressed: () {
                  if (activeTab.isLoading) {
                    activeTab.stopLoading();
                  } else {
                    activeTab.reload();
                  }
                },
              ),
            ],
          ),
          if (activeTab.isLoading)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: LinearProgressIndicator(
                value: activeTab.progress > 0 ? activeTab.progress : null,
                minHeight: 2,
                backgroundColor: Colors.transparent,
                valueColor: AlwaysStoppedAnimation<Color>(
                  activeTab.isPrivate ? palette.privateAccent : palette.accent,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Minimal bottom navigation bar for mobile devices.
class MobileBottomBar extends StatelessWidget {
  final BrowserTab activeTab;
  final int tabCount;
  final VoidCallback onNewTab;
  final VoidCallback onOpenTabOverview;
  final VoidCallback onOpenMoreActions;

  const MobileBottomBar({
    super.key,
    required this.activeTab,
    required this.tabCount,
    required this.onNewTab,
    required this.onOpenTabOverview,
    required this.onOpenMoreActions,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return GlassToolbar(
      height: 48 + bottomPadding,
      color: palette.toolbarGlass,
      borderTop: true,
      borderBottom: false,
      padding: EdgeInsets.only(left: 12, right: 12, bottom: bottomPadding),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            tooltip: 'Back',
            color: palette.textPrimary,
            disabledColor: palette.textMuted.withAlpha(100),
            onPressed: activeTab.canGoBack ? () => activeTab.goBack() : null,
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios_rounded, size: 18),
            tooltip: 'Forward',
            color: palette.textPrimary,
            disabledColor: palette.textMuted.withAlpha(100),
            onPressed: activeTab.canGoForward ? () => activeTab.goForward() : null,
          ),
          IconButton(
            icon: const Icon(Icons.add_rounded, size: 22),
            tooltip: 'New Tab',
            color: palette.textPrimary,
            onPressed: onNewTab,
          ),
          Tooltip(
            message: 'Tabs',
            child: InkWell(
              onTap: onOpenTabOverview,
              borderRadius: BorderRadius.circular(6),
              child: Container(
                constraints: const BoxConstraints(minWidth: 24, minHeight: 22),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: activeTab.isPrivate ? palette.privateSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: activeTab.isPrivate ? palette.privateAccent : palette.textSecondary,
                    width: 1.3,
                  ),
                ),
                child: Text(
                  '$tabCount',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: activeTab.isPrivate ? palette.privateAccent : palette.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_horiz_rounded, size: 22),
            tooltip: 'More Actions',
            color: palette.textPrimary,
            onPressed: onOpenMoreActions,
          ),
        ],
      ),
    );
  }
}
