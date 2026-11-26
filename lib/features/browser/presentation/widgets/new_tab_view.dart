import 'package:flutter/material.dart';
import '../../../../core/persistence/local_persistence_repository.dart';
import '../../../../core/theme/glass_theme.dart';
import '../../../../core/theme/hottea_logo.dart';
import 'site_favicon.dart';

/// Minimal New Tab start page for both Desktop and Mobile.
///
/// Displays only:
/// - HotTea minimal brand mark
/// - Clean search/address input
/// - Optional compact row of saved bookmarks or visited sites (when available)
class BrowserNewTabView extends StatefulWidget {
  final TextEditingController searchController;
  final List<BookmarkEntity> bookmarks;
  final List<HistoryEntry> history;
  final ValueChanged<String> onSubmitSearch;
  final ValueChanged<Uri> onOpenUrl;

  const BrowserNewTabView({
    super.key,
    required this.searchController,
    required this.bookmarks,
    required this.history,
    required this.onSubmitSearch,
    required this.onOpenUrl,
  });

  @override
  State<BrowserNewTabView> createState() => _BrowserNewTabViewState();
}

class _BrowserNewTabViewState extends State<BrowserNewTabView> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    widget.searchController.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant BrowserNewTabView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchController != widget.searchController) {
      oldWidget.searchController.removeListener(_onTextChanged);
      widget.searchController.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    widget.searchController.removeListener(_onTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  List<_ShortcutSite> _resolveShortcuts(int maxItems) {
    final seenUrls = <String>{};
    final items = <_ShortcutSite>[];

    for (final b in widget.bookmarks) {
      final key = b.url.toString();
      if (seenUrls.add(key)) {
        items.add(_ShortcutSite(title: b.title, url: b.url));
        if (items.length >= maxItems) return items;
      }
    }

    return items;
  }

  void _submit() {
    final query = widget.searchController.text.trim();
    if (query.isEmpty) return;
    widget.searchController.clear();
    widget.onSubmitSearch(query);
  }

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 600;
        final shortcuts = _resolveShortcuts(isCompact ? 4 : 6);
        final isFocused = _focusNode.hasFocus;

        return ColoredBox(
          color: palette.background,
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 20 : 32,
                vertical: isCompact ? 28 : 48,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isCompact ? 420 : 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HotTeaLogo(
                      size: isCompact ? 34 : 38,
                      strokeWidth: 1.8,
                    ),
                    SizedBox(height: isCompact ? 20 : 24),
                    AnimatedContainer(
                      duration: GlassTheme.animFast,
                      curve: Curves.easeOutCubic,
                      height: isCompact ? 42 : 46,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isFocused ? palette.accent : palette.border,
                          width: isFocused ? 1.2 : 1.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isFocused ? palette.accentSoft : palette.shadowColor,
                            blurRadius: isFocused ? 0 : 10,
                            spreadRadius: isFocused ? 2 : 0,
                            offset: isFocused ? Offset.zero : const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(left: 14, right: 10),
                            child: Icon(
                              Icons.search_rounded,
                              size: 18,
                              color: palette.textMuted,
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: widget.searchController,
                              focusNode: _focusNode,
                              textInputAction: TextInputAction.go,
                              autocorrect: false,
                              onSubmitted: (_) => _submit(),
                              style: TextStyle(
                                fontSize: isCompact ? 13.5 : 14,
                                color: palette.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Search or enter address',
                                hintStyle: TextStyle(
                                  fontSize: isCompact ? 13.5 : 14,
                                  color: palette.textMuted,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                          if (widget.searchController.text.trim().isNotEmpty)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.arrow_forward_rounded,
                                size: 17,
                                color: palette.accent,
                              ),
                              tooltip: 'Go',
                              onPressed: _submit,
                            )
                          else
                            const SizedBox(width: 12),
                        ],
                      ),
                    ),
                    if (shortcuts.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: shortcuts.map((site) {
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => widget.onOpenUrl(site.url),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                height: 32,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: palette.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: palette.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SiteFavicon(url: site.url, size: 14),
                                    const SizedBox(width: 7),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 112),
                                      child: Text(
                                        site.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: palette.textPrimary,
                                          fontWeight: FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ShortcutSite {
  final String title;
  final Uri url;

  const _ShortcutSite({required this.title, required this.url});
}
