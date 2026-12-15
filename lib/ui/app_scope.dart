import 'package:flutter/material.dart';

import '../data/register_store.dart';
import '../domain/money.dart';
import '../domain/replay.dart';

/// Puts the register where every screen can read it.
class RegisterScope extends InheritedNotifier<RegisterStore> {
  const RegisterScope({
    required RegisterStore super.notifier,
    required super.child,
    super.key,
  });

  static RegisterStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<RegisterScope>();
    assert(scope?.notifier != null, 'No RegisterScope above this widget');
    return scope!.notifier!;
  }
}

/// A titled card. Every screen is built of these.
class SectionCard extends StatelessWidget {
  const SectionCard({
    required this.title,
    required this.children,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            if (subtitle != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// One labelled fact. The note under it is where this app explains itself.
class FactRow extends StatelessWidget {
  const FactRow(
    this.label,
    this.value, {
    this.note,
    this.emphasise = false,
    this.warn = false,
    super.key,
  });

  final String label;
  final String value;
  final String? note;
  final bool emphasise;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = warn
        ? theme.colorScheme.error
        : emphasise
        ? theme.colorScheme.onSurface
        : theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              const SizedBox(width: 12),
              Text(
                value,
                textAlign: TextAlign.right,
                style:
                    (emphasise
                            ? theme.textTheme.titleMedium
                            : theme.textTheme.bodyMedium)
                        ?.copyWith(
                          color: color,
                          fontWeight: emphasise
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
              ),
            ],
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 48),
              child: Text(
                note!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A money fact, with the unit spelled out and its meaning under it.
class MoneyRow extends StatelessWidget {
  const MoneyRow(
    this.label,
    this.centavos, {
    this.note,
    this.emphasise = false,
    this.warn = false,
    super.key,
  });

  final String label;
  final int centavos;
  final String? note;
  final bool emphasise;
  final bool warn;

  @override
  Widget build(BuildContext context) => FactRow(
    label,
    formatPesos(centavos),
    note: note,
    emphasise: emphasise,
    warn: warn,
  );
}

/// The due state of one unit, as a chip with its own colour.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {this.daysOverdue = 0, super.key});

  final DueStatus status;
  final int daysOverdue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    late final Color background;
    late final Color foreground;
    switch (status) {
      case DueStatus.overdue:
        background = scheme.errorContainer;
        foreground = scheme.onErrorContainer;
      case DueStatus.dueSoon:
        background = scheme.tertiaryContainer;
        foreground = scheme.onTertiaryContainer;
      case DueStatus.noServiceHistory:
        background = scheme.secondaryContainer;
        foreground = scheme.onSecondaryContainer;
      case DueStatus.current:
        background = scheme.surfaceContainerHighest;
        foreground = scheme.onSurfaceVariant;
      case DueStatus.retired:
        background = scheme.surfaceContainerHighest;
        foreground = scheme.onSurfaceVariant;
    }
    final text = status == DueStatus.overdue && daysOverdue > 0
        ? '${status.label} by $daysOverdue day${daysOverdue == 1 ? '' : 's'}'
        : status.label;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Something the operator has to see. Never a toast that scrolls away.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    required this.text,
    this.title,
    this.severe = false,
    this.onDismiss,
    super.key,
  });

  final String? title;
  final String text;
  final bool severe;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = severe
        ? scheme.errorContainer
        : scheme.secondaryContainer;
    final foreground = severe
        ? scheme.onErrorContainer
        : scheme.onSecondaryContainer;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            severe ? Icons.error_outline : Icons.info_outline,
            color: foreground,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title != null)
                  Text(
                    title!,
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                Text(text, style: TextStyle(color: foreground)),
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              icon: Icon(Icons.close, color: foreground),
              tooltip: 'Dismiss',
            ),
        ],
      ),
    );
  }
}

/// What a screen shows when there is nothing in it yet - which is a fact
/// about the register, never a reassurance.
class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontStyle: FontStyle.italic,
      ),
    ),
  );
}
