import 'package:flutter/material.dart';
import '../../../../core/theme/glass_theme.dart';

/// Minimal, privacy-preserving site icon widget.
///
/// Renders a clean shield for private tabs, a globe for blank/internal pages,
/// or a crisp domain monogram badge without making external network requests.
class SiteFavicon extends StatelessWidget {
  final Uri? url;
  final bool isPrivate;
  final double size;
  final bool isActive;

  const SiteFavicon({
    super.key,
    required this.url,
    this.isPrivate = false,
    this.size = 16.0,
    this.isActive = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);

    if (isPrivate) {
      return Icon(
        Icons.shield_outlined,
        size: size,
        color: palette.privateAccent,
      );
    }

    final host = url?.host.trim() ?? '';
    if (url == null || url!.scheme == 'about' || host.isEmpty) {
      return Icon(
        Icons.language_rounded,
        size: size,
        color: isActive ? palette.textSecondary : palette.textMuted,
      );
    }

    final letter = _extractDomainInitial(host);

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.surfaceSubtle,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: palette.border, width: 0.8),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: (size * 0.58).clamp(8.5, 13.0),
          fontWeight: FontWeight.w600,
          height: 1.0,
          color: isActive ? palette.textPrimary : palette.textSecondary,
        ),
      ),
    );
  }

  String _extractDomainInitial(String host) {
    var cleaned = host.toLowerCase();
    if (cleaned.startsWith('www.')) {
      cleaned = cleaned.substring(4);
    }
    if (cleaned.isEmpty) return 'W';
    return cleaned[0].toUpperCase();
  }
}
