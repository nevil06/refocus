import 'package:flutter/material.dart';
import '../../app/theme.dart';

enum RefocusButtonVariant { primary, quiet, danger }

class RefocusButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final RefocusButtonVariant variant;
  final bool isFullWidth;

  const RefocusButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.variant = RefocusButtonVariant.primary,
    this.isFullWidth = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (background, foreground) = switch (variant) {
      RefocusButtonVariant.primary => (c.action, c.onAction),
      RefocusButtonVariant.quiet => (c.surfaceStrong, c.ink),
      RefocusButtonVariant.danger => (c.danger, c.onDanger),
    };
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: c.surfaceStrong,
        disabledForegroundColor: c.muted,
        minimumSize: Size(isFullWidth ? double.infinity : 64, isFullWidth ? 54 : 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: context.text.labelLarge,
        shape: const RoundedRectangleBorder(borderRadius: AppTheme.radius),
      ),
      child: Row(
        mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 10)],
          Flexible(child: Text(text, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

/// Rows that belong together, separated by thin lines.
class RowGroup extends StatelessWidget {
  final List<Widget> children;
  const RowGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(borderRadius: AppTheme.radius, side: BorderSide(color: c.line)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const Divider(indent: 16),
            child,
          ],
        ],
      ),
    );
  }
}

class RefocusRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  const RefocusRow({super.key, required this.title, this.subtitle, this.leading, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      minTileHeight: 60,
      leading: leading,
      title: Text(title, style: context.text.titleMedium),
      subtitle: subtitle == null ? null : Text(subtitle!, style: context.text.bodySmall),
      trailing: trailing ?? (onTap == null ? null : Icon(Icons.chevron_right_rounded, color: context.colors.muted)),
      onTap: onTap,
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? action;
  const SectionTitle(this.text, {super.key, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Semantics(header: true, child: Text(text, style: context.text.titleLarge)),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// One choice out of a few, all visible.
class ChoiceBar<T> extends StatelessWidget {
  final Map<T, String> options;
  final T? selected;
  final ValueChanged<T> onSelected;
  const ChoiceBar({super.key, required this.options, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final MapEntry(key: value, value: label) in options.entries)
          Semantics(
            button: true,
            selected: value == selected,
            child: Material(
              color: value == selected ? c.action : c.surface,
              shape: RoundedRectangleBorder(
                borderRadius: AppTheme.radius,
                side: BorderSide(color: value == selected ? c.action : c.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelected(value),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48, minWidth: 56),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Text(
                        label,
                        style: context.text.titleMedium!
                            .copyWith(color: value == selected ? c.onAction : c.ink),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A short message that something needs attention, with the way to fix it.
class Notice extends StatelessWidget {
  final String title;
  final String message;
  final String? actionText;
  final VoidCallback? onAction;
  const Notice({super.key, required this.title, required this.message, this.actionText, this.onAction});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: c.sand, borderRadius: AppTheme.radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.text.titleMedium!.copyWith(color: c.onSand, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(message, style: context.text.bodyMedium!.copyWith(color: c.onSand)),
          if (actionText != null) ...[
            const SizedBox(height: 10),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: c.onSand,
                foregroundColor: c.sand,
                minimumSize: const Size(64, 48),
                shape: const RoundedRectangleBorder(borderRadius: AppTheme.radius),
              ),
              child: Text(actionText!),
            ),
          ],
        ],
      ),
    );
  }
}

class EmptyMessage extends StatelessWidget {
  final String title;
  final String message;
  const EmptyMessage({super.key, required this.title, required this.message});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.text.titleMedium),
            const SizedBox(height: 4),
            Text(message, style: context.text.bodyMedium),
          ],
        ),
      );
}
