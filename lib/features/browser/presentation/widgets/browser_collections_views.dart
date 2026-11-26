import 'package:flutter/material.dart';
import '../../../../core/persistence/local_persistence_repository.dart';
import '../../../../core/theme/glass_theme.dart';
import '../../domain/download_item.dart';
import 'site_favicon.dart';

/// Clean list-based Bookmarks view.
class BookmarksListView extends StatelessWidget {
  final List<BookmarkEntity> bookmarks;
  final TextEditingController filterController;
  final String filterQuery;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onClearFilter;
  final ValueChanged<BookmarkEntity> onOpenBookmark;
  final ValueChanged<Uri> onOpenInNewTab;
  final ValueChanged<int> onDeleteBookmark;
  final VoidCallback onBookmarkActivePage;

  const BookmarksListView({
    super.key,
    required this.bookmarks,
    required this.filterController,
    required this.filterQuery,
    required this.onFilterChanged,
    required this.onClearFilter,
    required this.onOpenBookmark,
    required this.onOpenInNewTab,
    required this.onDeleteBookmark,
    required this.onBookmarkActivePage,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    final filtered = filterQuery.isEmpty
        ? bookmarks
        : bookmarks.where((b) {
            final q = filterQuery.toLowerCase();
            return b.title.toLowerCase().contains(q) ||
                b.url.toString().toLowerCase().contains(q);
          }).toList();

    return ColoredBox(
      color: palette.surface,
      child: Column(
        children: [
          _CollectionFilterBar(
            controller: filterController,
            query: filterQuery,
            hintText: 'Search bookmarks',
            onChanged: onFilterChanged,
            onClear: onClearFilter,
          ),
          Expanded(
            child: bookmarks.isEmpty
                ? _EmptyCollectionState(
                    icon: Icons.bookmarks_outlined,
                    title: 'No Bookmarks Saved',
                    actionLabel: 'Bookmark Current Page',
                    onAction: onBookmarkActivePage,
                  )
                : filtered.isEmpty
                    ? _EmptyCollectionState(
                        icon: Icons.search_off_rounded,
                        title: 'No matching bookmarks',
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => Divider(height: 1, color: palette.border),
                        itemBuilder: (context, index) {
                          final b = filtered[index];
                          return InkWell(
                            onTap: () => onOpenBookmark(b),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: Row(
                                children: [
                                  SiteFavicon(url: b.url, size: 18),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          b.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: palette.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          b.url.toString(),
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
                                  const SizedBox(width: 6),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                    padding: EdgeInsets.zero,
                                    icon: Icon(
                                      Icons.open_in_new_rounded,
                                      size: 15,
                                      color: palette.textSecondary,
                                    ),
                                    tooltip: 'Open in New Tab',
                                    onPressed: () => onOpenInNewTab(b.url),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                    padding: EdgeInsets.zero,
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      size: 16,
                                      color: palette.textMuted,
                                    ),
                                    tooltip: 'Delete Bookmark',
                                    onPressed: b.id != null ? () => onDeleteBookmark(b.id!) : null,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

/// Clean chronological History list view with subtle date separators.
class HistoryListView extends StatelessWidget {
  final List<HistoryEntry> history;
  final TextEditingController filterController;
  final String filterQuery;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onClearFilter;
  final ValueChanged<Uri> onOpenUrl;
  final ValueChanged<Uri> onOpenInNewTab;
  final ValueChanged<int> onDeleteEntry;
  final VoidCallback onClearAllHistory;

  const HistoryListView({
    super.key,
    required this.history,
    required this.filterController,
    required this.filterQuery,
    required this.onFilterChanged,
    required this.onClearFilter,
    required this.onOpenUrl,
    required this.onOpenInNewTab,
    required this.onDeleteEntry,
    required this.onClearAllHistory,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    final filtered = filterQuery.isEmpty
        ? history
        : history.where((h) {
            final q = filterQuery.toLowerCase();
            return h.title.toLowerCase().contains(q) ||
                h.url.toString().toLowerCase().contains(q);
          }).toList();

    final rows = _buildGroupedRows(filtered);

    return ColoredBox(
      color: palette.surface,
      child: Column(
        children: [
          _CollectionFilterBar(
            controller: filterController,
            query: filterQuery,
            hintText: 'Search history',
            onChanged: onFilterChanged,
            onClear: onClearFilter,
            trailing: history.isNotEmpty
                ? TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: onClearAllHistory,
                    child: Text(
                      'Clear',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.danger,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )
                : null,
          ),
          Expanded(
            child: history.isEmpty
                ? const _EmptyCollectionState(
                    icon: Icons.history_rounded,
                    title: 'No Browsing History',
                  )
                : filtered.isEmpty
                    ? const _EmptyCollectionState(
                        icon: Icons.search_off_rounded,
                        title: 'No matching history entries',
                      )
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (context, index) {
                          final row = rows[index];
                          if (row.dateHeader != null) {
                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                              decoration: BoxDecoration(
                                color: palette.background,
                                border: Border(
                                  bottom: BorderSide(color: palette.border),
                                ),
                              ),
                              child: Text(
                                row.dateHeader!,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textSecondary,
                                ),
                              ),
                            );
                          }

                          final h = row.entry!;
                          return DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: palette.border),
                              ),
                            ),
                            child: InkWell(
                              onTap: () => onOpenUrl(h.url),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                child: Row(
                                  children: [
                                    SiteFavicon(url: h.url, size: 17),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            h.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w400,
                                              color: palette.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            h.url.toString(),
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
                                    const SizedBox(width: 8),
                                    Text(
                                      _formatTime(h.visitedAt),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: palette.textMuted,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                      padding: EdgeInsets.zero,
                                      icon: Icon(
                                        Icons.open_in_new_rounded,
                                        size: 14,
                                        color: palette.textSecondary,
                                      ),
                                      tooltip: 'Open in New Tab',
                                      onPressed: () => onOpenInNewTab(h.url),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                      padding: EdgeInsets.zero,
                                      icon: Icon(
                                        Icons.close_rounded,
                                        size: 15,
                                        color: palette.textMuted,
                                      ),
                                      tooltip: 'Delete Entry',
                                      onPressed: h.id != null ? () => onDeleteEntry(h.id!) : null,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  List<_HistoryListRow> _buildGroupedRows(List<HistoryEntry> entries) {
    final result = <_HistoryListRow>[];
    String? currentHeader;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    for (final entry in entries) {
      final local = entry.visitedAt.toLocal();
      final visitDay = DateTime(local.year, local.month, local.day);
      final String header;
      if (visitDay == today) {
        header = 'Today';
      } else if (visitDay == yesterday) {
        header = 'Yesterday';
      } else {
        header = '${_monthName(visitDay.month)} ${visitDay.day}, ${visitDay.year}';
      }

      if (header != currentHeader) {
        currentHeader = header;
        result.add(_HistoryListRow.header(header));
      }
      result.add(_HistoryListRow.item(entry));
    }

    return result;
  }

  String _monthName(int month) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[(month - 1).clamp(0, 11)];
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    return '${local.hour.toString().padLeft(2, "0")}:${local.minute.toString().padLeft(2, "0")}';
  }
}

class _HistoryListRow {
  final String? dateHeader;
  final HistoryEntry? entry;

  const _HistoryListRow.header(this.dateHeader) : entry = null;
  const _HistoryListRow.item(this.entry) : dateHeader = null;
}

/// Clean list-based Downloads view.
class DownloadsListView extends StatelessWidget {
  final List<DownloadItem> downloads;
  final ValueChanged<String> onCancelDownload;
  final VoidCallback onClearCompleted;
  final ValueChanged<DownloadItem>? onOpenDownload;
  final ValueChanged<String>? onRetryDownload;

  const DownloadsListView({
    super.key,
    required this.downloads,
    required this.onCancelDownload,
    required this.onClearCompleted,
    this.onOpenDownload,
    this.onRetryDownload,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);

    if (downloads.isEmpty) {
      return ColoredBox(
        color: palette.surface,
        child: const _EmptyCollectionState(
          icon: Icons.download_outlined,
          title: 'No Downloads',
        ),
      );
    }

    return ColoredBox(
      color: palette.surface,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: palette.background,
              border: Border(bottom: BorderSide(color: palette.border)),
            ),
            child: Row(
              children: [
                Text(
                  '${downloads.length} ${downloads.length == 1 ? 'file' : 'files'}',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: onClearCompleted,
                  child: Text(
                    'Clear Completed',
                    style: TextStyle(fontSize: 12, color: palette.accent),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: downloads.length,
              separatorBuilder: (_, _) => Divider(height: 1, color: palette.border),
              itemBuilder: (context, index) {
                final item = downloads[index];
                final isDownloading = item.status == DownloadStatus.downloading ||
                    item.status == DownloadStatus.pending;

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Icon(
                        _statusIcon(item.status),
                        size: 19,
                        color: _statusColor(palette, item.status),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.filename,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${_statusLabel(item.status)}  ·  ${item.formattedSize}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.textSecondary,
                              ),
                            ),
                            if (item.status == DownloadStatus.failed &&
                                item.errorMessage != null &&
                                item.errorMessage!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                item.errorMessage!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: palette.danger,
                                ),
                              ),
                            ],
                            if (isDownloading) ...[
                              const SizedBox(height: 6),
                              LinearProgressIndicator(
                                value: item.progress > 0 ? item.progress : null,
                                minHeight: 2.5,
                                backgroundColor: palette.border,
                                valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isDownloading)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          padding: EdgeInsets.zero,
                          tooltip: 'Cancel Download',
                          icon: Icon(Icons.close_rounded, size: 16, color: palette.textSecondary),
                          onPressed: () => onCancelDownload(item.id),
                        )
                      else if ((item.status == DownloadStatus.failed ||
                              item.status == DownloadStatus.cancelled) &&
                          onRetryDownload != null)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          padding: EdgeInsets.zero,
                          tooltip: 'Retry Download',
                          icon: Icon(Icons.refresh_rounded, size: 16, color: palette.accent),
                          onPressed: () => onRetryDownload!(item.id),
                        )
                      else if (item.status == DownloadStatus.completed &&
                          item.localPath != null &&
                          onOpenDownload != null)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          padding: EdgeInsets.zero,
                          tooltip: 'Show File Location',
                          icon: Icon(
                            Icons.folder_open_outlined,
                            size: 16,
                            color: palette.textSecondary,
                          ),
                          onPressed: () => onOpenDownload!(item),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  IconData _statusIcon(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.completed:
        return Icons.check_circle_outline_rounded;
      case DownloadStatus.failed:
        return Icons.error_outline_rounded;
      case DownloadStatus.cancelled:
        return Icons.remove_circle_outline_rounded;
      case DownloadStatus.pending:
      case DownloadStatus.downloading:
        return Icons.insert_drive_file_outlined;
    }
  }

  Color _statusColor(BrowserPalette palette, DownloadStatus status) {
    switch (status) {
      case DownloadStatus.completed:
        return palette.success;
      case DownloadStatus.failed:
        return palette.danger;
      case DownloadStatus.cancelled:
        return palette.textMuted;
      case DownloadStatus.pending:
      case DownloadStatus.downloading:
        return palette.accent;
    }
  }

  String _statusLabel(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.pending:
        return 'Starting';
      case DownloadStatus.downloading:
        return 'Downloading';
      case DownloadStatus.completed:
        return 'Completed';
      case DownloadStatus.failed:
        return 'Failed';
      case DownloadStatus.cancelled:
        return 'Cancelled';
    }
  }
}

class _CollectionFilterBar extends StatelessWidget {
  final TextEditingController controller;
  final String query;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final Widget? trailing;

  const _CollectionFilterBar({
    required this.controller,
    required this.query,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 33,
              decoration: BoxDecoration(
                color: palette.addressBarBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.border),
              ),
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: TextStyle(fontSize: 12.5, color: palette.textMuted),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 16,
                    color: palette.textMuted,
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 34, maxHeight: 32),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          padding: EdgeInsets.zero,
                          icon: Icon(Icons.clear_rounded, size: 14, color: palette.textSecondary),
                          onPressed: onClear,
                        )
                      : null,
                  suffixIconConstraints: const BoxConstraints(minWidth: 28, maxHeight: 32),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _EmptyCollectionState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyCollectionState({
    required this.icon,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: palette.textMuted),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: palette.textSecondary,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.textPrimary,
                  side: BorderSide(color: palette.border),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: onAction,
                child: Text(actionLabel!, style: const TextStyle(fontSize: 12)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
