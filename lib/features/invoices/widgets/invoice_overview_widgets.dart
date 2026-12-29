import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/app_strings.dart';
import '../../../core/ios_theme.dart';
import '../../../core/money.dart';
import '../../../data/models/invoice.dart';

/// Minimal borderless header icon button with an optional orange notification dot.
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.showBadge = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool showBadge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, size: 22, color: scheme.primary),
        ),
        if (showBadge)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: IosDesignTheme.systemOrange,
                shape: BoxShape.circle,
                border: Border.all(
                  color: scheme.surface,
                  width: 1.5,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Ultra-minimal hero card displaying only open invoices total and total count.
class InvoiceFinanceHeroCard extends StatelessWidget {
  const InvoiceFinanceHeroCard({
    super.key,
    required this.strings,
    required this.openTotalCents,
    required this.totalCount,
  });

  final AppStrings strings;
  final int openTotalCents;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final isApple = IosDesignTheme.isApplePlatform(context);
    final scheme = Theme.of(context).colorScheme;
    final lang = strings.lang;

    final fg = isApple
        ? IosDesignTheme.heroForeground
        : scheme.onPrimaryContainer;
    final fgMuted = isApple
        ? IosDesignTheme.heroForegroundMuted
        : scheme.onPrimaryContainer.withValues(alpha: 0.78);
    final pillBg = isApple
        ? IosDesignTheme.heroBadgeBackground
        : scheme.surface.withValues(alpha: 0.72);
    final pillFg = isApple ? IosDesignTheme.heroForeground : scheme.onSurface;

    final content = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.openInvoicesLabel,
                style: TextStyle(
                  color: fgMuted,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  MoneyFormatter.formatEuroCents(
                    openTotalCents,
                    language: lang,
                  ),
                  style: TextStyle(
                    color: fg,
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.0,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: pillBg,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            strings.totalCount(totalCount),
            style: TextStyle(
              color: pillFg,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

    if (isApple) {
      return IosHeroGradientCard(child: content);
    }
    return Card(
      color: scheme.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: content,
      ),
    );
  }
}

/// Airy, unboxed onboarding empty state when no invoices exist, or compact filter-empty state.
class EmptyInvoicesCard extends StatelessWidget {
  const EmptyInvoicesCard({
    super.key,
    required this.strings,
    required this.hasAnyInvoices,
    required this.onCreateFirst,
    required this.onImportCsv,
    required this.onResetFilters,
  });

  final AppStrings strings;
  final bool hasAnyInvoices;
  final VoidCallback onCreateFirst;
  final VoidCallback onImportCsv;
  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (hasAnyInvoices) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(
                Icons.filter_list_off_rounded,
                size: 36,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 10),
              Text(
                strings.noInvoicesTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onResetFilters,
                child: Text(strings.resetFiltersButton),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 52),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              Icons.receipt_long_rounded,
              size: 30,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            strings.emptyWelcomeTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            strings.emptyWelcomeSubtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onCreateFirst,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(strings.firstInvoiceButton),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onImportCsv,
            child: Text(strings.importCsvButton),
          ),
        ],
      ),
    );
  }
}

/// Clean minimalist invoice row card with soft status icon, overdue badge, swipe & long-press delete.
class InvoiceListTileCard extends StatelessWidget {
  const InvoiceListTileCard({
    super.key,
    required this.invoice,
    required this.strings,
    required this.overdueDays,
    required this.onTap,
    required this.onConfirmDelete,
  });

  final Invoice invoice;
  final AppStrings strings;
  final int overdueDays;
  final VoidCallback onTap;
  final Future<bool> Function() onConfirmDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lang = strings.lang;
    final isOverdue = overdueDays > 0;
    final badgeColor = _badgeColor(scheme, isOverdue);
    final badgeLabel = isOverdue
        ? strings.overdueShortBadge(overdueDays)
        : invoice.isCreditNote
            ? invoice.documentType.label(lang)
            : invoice.status.label(lang);

    return Dismissible(
      key: ValueKey('invoice_${invoice.id ?? invoice.hashCode}'),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: scheme.error,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          Icons.delete_outline,
          color: scheme.onError,
        ),
      ),
      confirmDismiss: (_) => onConfirmDelete(),
      child: Card(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              _statusIcon(isOverdue),
              size: 18,
              color: badgeColor,
            ),
          ),
          title: Text(
            invoice.clientNameSnapshot,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            '${invoice.invoiceNumber ?? strings.draftLabel}'
            '${invoice.isCreditNote && (invoice.referenceInvoiceNumber ?? '').isNotEmpty ? ' (${strings.tr('zu', 'for')} ${invoice.referenceInvoiceNumber})' : ''}'
            '  •  '
            '${MoneyFormatter.formatDate(invoice.issueDate, language: lang)}'
            '${invoice.language == AppLanguage.en ? '  •  EN' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                MoneyFormatter.formatEuroCents(
                  invoice.totals.grossTotalCents,
                  language: lang,
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 3),
              IosStatusBadge(
                label: badgeLabel,
                color: badgeColor,
              ),
            ],
          ),
          onTap: onTap,
          onLongPress: () {
            unawaited(onConfirmDelete());
          },
        ),
      ),
    );
  }

  IconData _statusIcon(bool isOverdue) {
    if (invoice.isCreditNote) return Icons.assignment_return_rounded;
    if (isOverdue) return Icons.schedule_rounded;
    return switch (invoice.status) {
      InvoiceStatus.paid => Icons.check_circle_rounded,
      InvoiceStatus.cancelled => Icons.cancel_outlined,
      InvoiceStatus.draft => Icons.edit_note_rounded,
      InvoiceStatus.finalized || InvoiceStatus.sent => Icons.description_rounded,
    };
  }

  Color _badgeColor(ColorScheme scheme, bool isOverdue) {
    if (invoice.isCreditNote) return IosDesignTheme.systemIndigo;
    if (isOverdue) return IosDesignTheme.systemOrange;
    return switch (invoice.status) {
      InvoiceStatus.paid => IosDesignTheme.systemGreen,
      InvoiceStatus.cancelled => IosDesignTheme.systemRed,
      InvoiceStatus.draft => scheme.onSurfaceVariant,
      InvoiceStatus.finalized || InvoiceStatus.sent => IosDesignTheme.systemBlue,
    };
  }
}
