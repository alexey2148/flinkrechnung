import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/app_strings.dart';
import '../../../core/ios_theme.dart';
import '../../../core/money.dart';
import '../../../data/models/invoice.dart';

/// Compact rounded header icon button with an optional orange notification dot.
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.1)
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(13),
            ),
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: tooltip,
              onPressed: onPressed,
              icon: Icon(icon, size: 20, color: scheme.primary),
            ),
          ),
          if (showBadge)
            Positioned(
              right: 2,
              top: 2,
              child: Container(
                width: 9,
                height: 9,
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
      ),
    );
  }
}

/// Modern banking-style summary hero card with open, monthly paid, and overdue KPIs.
class InvoiceFinanceHeroCard extends StatelessWidget {
  const InvoiceFinanceHeroCard({
    super.key,
    required this.strings,
    required this.openTotalCents,
    required this.paidThisMonthCents,
    required this.overdueCount,
    required this.totalCount,
    required this.onTapOverdue,
  });

  final AppStrings strings;
  final int openTotalCents;
  final int paidThisMonthCents;
  final int overdueCount;
  final int totalCount;
  final VoidCallback onTapOverdue;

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
    final dividerColor = isApple
        ? Colors.white.withValues(alpha: 0.18)
        : scheme.onPrimaryContainer.withValues(alpha: 0.16);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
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
                  const SizedBox(height: 4),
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
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.9,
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
        ),
        const SizedBox(height: 16),
        Divider(height: 1, thickness: 0.8, color: dividerColor),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.paidThisMonthLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fgMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    MoneyFormatter.formatEuroCents(
                      paidThisMonthCents,
                      language: lang,
                    ),
                    style: TextStyle(
                      color: fg,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: overdueCount > 0 ? onTapOverdue : null,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: overdueCount > 0
                      ? IosDesignTheme.systemOrange.withValues(
                          alpha: isApple ? 0.28 : 0.22,
                        )
                      : pillBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      strings.overdueLabel,
                      style: TextStyle(
                        color: overdueCount > 0
                            ? (isApple
                                ? Colors.white.withValues(alpha: 0.92)
                                : IosDesignTheme.systemOrange)
                            : fgMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      strings.overdueCountValue(overdueCount),
                      style: TextStyle(
                        color: overdueCount > 0
                            ? (isApple
                                ? Colors.white
                                : IosDesignTheme.systemOrange)
                            : pillFg,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
        padding: const EdgeInsets.all(18),
        child: content,
      ),
    );
  }
}

/// Friendly onboarding empty state when no invoices exist, or compact filter-empty state.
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
                size: 38,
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

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                Icons.receipt_long_rounded,
                size: 34,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 16),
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
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onCreateFirst,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(strings.firstInvoiceButton),
              ),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: onImportCsv,
              icon: const Icon(Icons.file_upload_outlined, size: 18),
              label: Text(strings.importCsvButton),
            ),
          ],
        ),
      ),
    );
  }
}

/// Section header grouping invoices by month with monthly total.
class InvoiceMonthHeader extends StatelessWidget {
  const InvoiceMonthHeader({
    super.key,
    required this.label,
    required this.totalCents,
    required this.language,
  });

  final String label;
  final int totalCents;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: muted,
              letterSpacing: 0.1,
            ),
          ),
          Text(
            MoneyFormatter.formatEuroCents(totalCents, language: language),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: muted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Banking-style invoice row card with status icon, overdue badge, swipe & long-press delete.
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
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _statusIcon(isOverdue),
              size: 20,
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
