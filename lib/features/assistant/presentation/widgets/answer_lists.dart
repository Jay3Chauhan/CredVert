import 'package:flutter/material.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_icons.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/utils/context_ext.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/app_surface.dart';
import '../../../../core/widgets/card_thumb.dart';
import '../../domain/entities/chat.dart';

/// Rows in one bordered box, with hairlines between them.
class _RowBox extends StatelessWidget {
  final List<Widget> rows;
  const _RowBox({required this.rows});

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: context.colors.border),
            row,
          ],
        ],
      ),
    );
  }
}

/// The catalog cards in an answer. Each row opens the card's page.
class ChatCardList extends StatelessWidget {
  final List<ChatCard> cards;
  final ValueChanged<ChatCard> onOpen;

  const ChatCardList({super.key, required this.cards, required this.onOpen});

  static String _fee(ChatCard card) {
    if (card.isLifetimeFree) return 'Lifetime free';
    final fee = card.renewalFee;
    if (fee == null) return 'Fee not listed';
    return fee == 0 ? 'No renewal fee' : '${CurrencyFormatter.format(fee)} a year';
  }

  static (String, String) _reward(ChatCard card) {
    final rate = card.ratePercent;
    if (rate == null) return ('–', 'not listed');
    final value = CurrencyFormatter.formatPercentage(rate);
    if (rate == 0) return (value, 'on this spend');
    final max = card.rateUpTo;
    if (max != null) {
      return ('${value.replaceAll('%', '')}–${CurrencyFormatter.formatPercentage(max)}', 'depends on spend');
    }
    return ('${card.rateIsEstimate ? '~' : ''}$value', card.isBaseRate ? 'base rate' : 'back');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _RowBox(
      rows: [
        for (final card in cards)
          PressableScale(
            onTap: () => onOpen(card),
            child: Padding(
              padding: const EdgeInsets.all(AppDimensions.p12),
              child: Row(
                children: [
                  CardThumb(
                    cardName: card.name,
                    bankName: card.bank,
                    network: card.network,
                    imageUrl: card.imageUrl,
                    width: 56,
                  ),
                  const SizedBox(width: AppDimensions.p12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(card.name, style: context.text.titleSmall),
                        const SizedBox(height: AppDimensions.p2),
                        Text(_fee(card), style: context.text.bodySmall),
                        if (card.estimatedReward != null)
                          Text(
                            'Earns about ${CurrencyFormatter.format(card.estimatedReward!)}',
                            style: context.text.bodySmall!.copyWith(color: c.success),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppDimensions.p8),
                  // Limited, so the name keeps its room on small phones with large text.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 88),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(_reward(card).$1, style: AppTypography.numeric(15, color: c.textPrimary)),
                        ),
                        Text(
                          _reward(card).$2,
                          textAlign: TextAlign.end,
                          style: context.text.labelSmall!.copyWith(letterSpacing: 0),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppDimensions.p4),
                  Icon(AppIcons.chevronRight, size: AppDimensions.iconSm, color: c.textTertiary),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The user's own cards, soonest payment first.
class DueCardList extends StatelessWidget {
  final List<DueCard> cards;
  final ValueChanged<DueCard> onOpen;

  const DueCardList({super.key, required this.cards, required this.onOpen});

  static String _due(int days) => switch (days) {
        0 => 'Due today',
        1 => 'Due tomorrow',
        _ => 'Due in $days days',
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sorted = [...cards]..sort((a, b) => (a.daysUntilDue ?? 99).compareTo(b.daysUntilDue ?? 99));
    return _RowBox(
      rows: [
        for (final item in sorted)
          PressableScale(
            onTap: () => onOpen(item),
            child: Padding(
              padding: const EdgeInsets.all(AppDimensions.p12),
              child: Row(
                children: [
                  CardThumb(
                    cardName: item.card.name,
                    bankName: item.card.bank,
                    network: item.card.network,
                    imageUrl: item.card.imageUrl,
                    width: 52,
                  ),
                  const SizedBox(width: AppDimensions.p12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.card.label, style: context.text.titleSmall),
                        const SizedBox(height: AppDimensions.p2),
                        Text(
                          [
                            if (item.card.last4Digits != null) '•• ${item.card.last4Digits}',
                            item.dueDay == null ? 'no due day yet' : 'due on the ${ordinal(item.dueDay!)}',
                          ].join(' · '),
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (item.daysUntilDue != null)
                    AppTag(label: _due(item.daysUntilDue!), color: item.daysUntilDue! <= 3 ? c.warning : c.success),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// 1st, 2nd, 3rd, 4th, 11th.
String ordinal(int day) {
  if (day % 100 >= 10 && day % 100 <= 20) return '${day}th';
  return '$day${switch (day % 10) { 1 => 'st', 2 => 'nd', 3 => 'rd', _ => 'th' }}';
}
