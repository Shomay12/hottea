import 'dart:ui';
import 'package:flutter/material.dart';
import 'glass_theme.dart';

/// Restrained translucent glass surface for contextual menus and floating controls.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final double blur;
  final Color? color;
  final BorderRadius? borderRadius;
  final Color? borderColor;
  final double borderWidth;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final BoxConstraints? constraints;
  final List<BoxShadow>? shadows;
  final VoidCallback? onTap;

  const GlassSurface({
    super.key,
    required this.child,
    this.blur = GlassTheme.blurStandard,
    this.color,
    this.borderRadius,
    this.borderColor,
    this.borderWidth = 1.0,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.constraints,
    this.shadows,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    final effectiveRadius = borderRadius ?? BorderRadius.circular(GlassTheme.radiusMd);
    final effectiveColor = color ?? palette.menuGlass;
    final effectiveBorder = borderColor ?? palette.border;

    Widget surface = ClipRRect(
      borderRadius: effectiveRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          width: width,
          height: height,
          constraints: constraints,
          padding: padding,
          decoration: BoxDecoration(
            color: effectiveColor,
            borderRadius: effectiveRadius,
            border: Border.all(color: effectiveBorder, width: borderWidth),
            boxShadow: shadows ??
                [
                  BoxShadow(
                    color: palette.shadowColor,
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
          ),
          child: child,
        ),
      ),
    );

    if (margin != null) {
      surface = Padding(padding: margin!, child: surface);
    }

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: effectiveRadius,
          child: surface,
        ),
      );
    }

    return surface;
  }
}

/// Subtle glassmorphic horizontal bar for browser tab strips, toolbars, and mobile bars.
class GlassToolbar extends StatelessWidget implements PreferredSizeWidget {
  final Widget child;
  final double height;
  final Color? color;
  final double blur;
  final bool borderBottom;
  final bool borderTop;
  final EdgeInsetsGeometry padding;

  const GlassToolbar({
    super.key,
    required this.child,
    this.height = 46.0,
    this.color,
    this.blur = GlassTheme.blurStandard,
    this.borderBottom = true,
    this.borderTop = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 10),
  });

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            color: color ?? palette.toolbarGlass,
            border: Border(
              bottom: borderBottom
                  ? BorderSide(color: palette.border, width: 1.0)
                  : BorderSide.none,
              top: borderTop
                  ? BorderSide(color: palette.border, width: 1.0)
                  : BorderSide.none,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Minimal browser toolbar icon button with short hover and active states.
class GlassIconButton extends StatefulWidget {
  final Widget icon;
  final String? tooltip;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final Color? color;
  final Color? iconColor;
  final Color? hoverColor;
  final bool isActive;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.tooltip,
    this.onPressed,
    this.size = 30.0,
    this.iconSize = 18.0,
    this.color,
    this.iconColor,
    this.hoverColor,
    this.isActive = false,
  });

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    final isEnabled = widget.onPressed != null;

    final backgroundColor = widget.isActive
        ? palette.accentSoft
        : (_isHovered && isEnabled
            ? (widget.hoverColor ?? palette.hoverOverlay)
            : (widget.color ?? Colors.transparent));

    final resolvedIconColor = !isEnabled
        ? palette.textMuted.withAlpha(110)
        : (widget.iconColor ??
            (widget.isActive
                ? palette.accent
                : (_isHovered ? palette.textPrimary : palette.textSecondary)));

    Widget button = MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: GlassTheme.animFast,
        curve: Curves.easeOutCubic,
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(GlassTheme.radiusSm),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onPressed,
            borderRadius: BorderRadius.circular(GlassTheme.radiusSm),
            child: Center(
              child: IconTheme(
                data: IconThemeData(
                  size: widget.iconSize,
                  color: resolvedIconColor,
                ),
                child: widget.icon,
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      button = Tooltip(
        message: widget.tooltip!,
        child: button,
      );
    }

    return button;
  }
}

/// Clean surface container preserved for optional glass card usages.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double blur;
  final BorderRadius? borderRadius;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.onTap,
    this.color,
    this.borderColor,
    this.blur = GlassTheme.blurLow,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    return GlassSurface(
      onTap: onTap,
      margin: margin,
      padding: padding,
      color: color ?? palette.surface,
      borderColor: borderColor ?? palette.border,
      blur: blur,
      borderRadius: borderRadius ?? BorderRadius.circular(GlassTheme.radiusMd),
      child: child,
    );
  }
}

/// Calm, solid warm off-white canvas background without decorative gradients.
class AmbientCanvasBackground extends StatelessWidget {
  final Widget child;

  const AmbientCanvasBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    return ColoredBox(
      color: palette.background,
      child: child,
    );
  }
}
