import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_icons.dart';
import '../../../../core/utils/app_toast.dart';
import '../../../../core/utils/context_ext.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_illustration.dart';
import '../../../../core/widgets/app_surface.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../catalog/presentation/screens/card_detail_screen.dart';
import '../../../content/content_actions.dart';
import '../../../shell/presentation/providers/navigation_provider.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../domain/entities/chat.dart';
import '../providers/assistant_provider.dart';
import 'action_form.dart';
import 'answer_lists.dart';
import 'answer_markdown.dart';

class UserMessage extends StatelessWidget {
  final String text;
  const UserMessage({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bubble = Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(maxWidth: context.screenWidth * 0.82),
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.p14, vertical: AppDimensions.p10),
        decoration: BoxDecoration(
          color: c.tint(c.accent, c.isDark ? 0.18 : 0.14),
          borderRadius: AppDimensions.roundedLg.copyWith(
            bottomRight: const Radius.circular(AppDimensions.radiusXs),
          ),
        ),
        child: Text(text, style: context.text.bodyLarge!.copyWith(color: c.textPrimary)),
      ),
    );
    return MediaQuery.disableAnimationsOf(context) ? bubble : bubble.animate().fadeIn(duration: AppDimensions.fastAnim);
  }
}

/// One answer: text, then what belongs to it.
class AssistantMessage extends StatelessWidget {
  final ChatMessage message;
  final bool isLast;
  final ValueChanged<String> onAsk;

  const AssistantMessage({super.key, required this.message, required this.isLast, required this.onAsk});

  void _openSource(BuildContext context, ChatSource source) {
    if (source.cardSlug != null) {
      CardDetailScreen.open(context, slug: source.cardSlug!);
    } else if (source.url != null) {
      openExternalUrl(context, source.url!);
    }
  }

  void _openWallet(BuildContext context, DueCard card) {
    context.read<WalletProvider>().focusCard(card.userCardId);
    context.read<NavigationProvider>().setIndex(NavigationProvider.wallet);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _signIn(BuildContext context) {
    final auth = context.read<AuthProvider>();
    Navigator.of(context).popUntil((route) => route.isFirst);
    auth.exitGuest();
  }

  @override
  Widget build(BuildContext context) {
    final details = message.details;
    final isDone = message.state == MessageState.done;
    final blocks = <Widget>[
      if (message.state == MessageState.waiting) _Waiting(hasSources: details.sources.isNotEmpty),
      if (message.text.isNotEmpty)
        Semantics(
          // Read out once, when the answer is complete.
          liveRegion: isLast && isDone,
          child: AnswerMarkdown(
            text: message.text,
            sources: details.sources,
            onSource: (s) => _openSource(context, s),
          ),
        ),
      if (message.state == MessageState.stopped)
        Text('You stopped this answer.', style: context.text.bodySmall),
      if (message.state == MessageState.failed) _Failed(message: message),
      if (isDone && details.action != null) ActionForm(message: message, onSignIn: () => _signIn(context)),
      if (message.isOver && details.wallet.isNotEmpty)
        DueCardList(cards: details.wallet, onOpen: (card) => _openWallet(context, card)),
      if (message.isOver && details.cards.isNotEmpty)
        ChatCardList(cards: details.cards, onOpen: (card) => CardDetailScreen.open(context, slug: card.slug)),
      for (final notice in details.notices)
        InlineNotice(icon: AppIcons.warning, color: context.colors.warning, message: notice),
      if (isLast && isDone && details.needsWallet) _AiOffer(message: message),
      if (message.isOver && message.text.isNotEmpty)
        _Footer(message: message, onSource: (s) => _openSource(context, s)),
      if (isLast && isDone && details.suggestions.isNotEmpty)
        Wrap(
          spacing: AppDimensions.p8,
          runSpacing: AppDimensions.p8,
          children: [for (final s in details.suggestions) SuggestionChip(text: s, onTap: () => onAsk(s))],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, block) in blocks.indexed) ...[
          if (i > 0) const SizedBox(height: AppDimensions.p14),
          block,
        ],
      ],
    );
  }
}

/// A question that can be tapped. Wraps onto several lines on small phones.
class SuggestionChip extends StatelessWidget {
  final String text;
  final VoidCallback onTap;

  const SuggestionChip({super.key, required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      onTap: onTap,
      borderRadius: AppDimensions.roundedLg,
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.p14, vertical: AppDimensions.p10),
      child: Text(text, style: context.text.labelMedium),
    );
  }
}

class _Waiting extends StatelessWidget {
  final bool hasSources;
  const _Waiting({required this.hasSources});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          AppIllustration(
            asset: hasSources ? AppAssets.assistantWriting : AppAssets.assistantSearching,
            fallback: AppIcons.sparkles,
            height: AppDimensions.avatarSm,
            repeat: true,
          ),
          const SizedBox(width: AppDimensions.p10),
          Expanded(
            child: Text(
              hasSources ? 'Writing your answer…' : 'Looking through the cards…',
              style: context.text.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  final ChatMessage message;
  const _Failed({required this.message});

  @override
  Widget build(BuildContext context) {
    final busy = context.select<AssistantProvider, bool>((p) => p.isAnswering);
    final retry = AppButton.outline(
      label: 'Try again',
      icon: AppIcons.refresh,
      compact: true,
      expand: false,
      onPressed: busy ? null : () => context.read<AssistantProvider>().retry(message),
    );
    final explanation = Row(
      children: [
        AppIllustration(
          asset: message.networkError ? AppAssets.offlineMark : AppAssets.alert,
          fallback: message.networkError ? AppIcons.offline : AppIcons.warning,
          height: AppDimensions.iconLg,
        ),
        const SizedBox(width: AppDimensions.p8),
        Expanded(
          child: Text(
            message.error ?? 'Something went wrong.',
            style: context.text.bodyMedium!.copyWith(color: context.colors.textPrimary),
          ),
        ),
      ],
    );
    return AppSurface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          explanation,
          const SizedBox(height: AppDimensions.p12),
          retry,
        ],
      ),
    );
  }
}

/// The answer came from the wallet without AI. Offers one, with permission.
class _AiOffer extends StatelessWidget {
  final ChatMessage message;
  const _AiOffer({required this.message});

  @override
  Widget build(BuildContext context) {
    void answer({required bool always}) =>
        context.read<AssistantProvider>().answerWithAi(message, always: always);
    return AppSurface(
      tone: SurfaceTone.alt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This came straight from your card data. An AI answer can explain more. '
            'It sees only the names of your cards.',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: AppDimensions.p10),
          Row(
            children: [
              Expanded(
                child: AppButton.outline(
                  label: 'Just once',
                  compact: true,
                  onPressed: () => answer(always: false),
                ),
              ),
              const SizedBox(width: AppDimensions.p8),
              Expanded(
                child: AppButton.outline(
                  label: 'Always allow',
                  compact: true,
                  onPressed: () => answer(always: true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sources, copy, and thumbs.
class _Footer extends StatelessWidget {
  final ChatMessage message;
  final ValueChanged<ChatSource> onSource;

  const _Footer({required this.message, required this.onSource});

  static final RegExp _marks = RegExp(r'\s*\[\d+(?:,\s*\d+)*\]');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canRate = message.serverId != null && message.details.action == null;
    void rate(int rating) => context.read<AssistantProvider>().rate(message, rating);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppDimensions.p6,
          runSpacing: AppDimensions.p6,
          children: [
            for (final source in message.details.usedSources)
              _SourceChip(source: source, onTap: () => onSource(source)),
          ],
        ),
        Row(
          children: [
            AppIconButton(
              icon: AppIcons.copy,
              tooltip: 'Copy answer',
              filled: false,
              color: c.textTertiary,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: message.text.replaceAll(_marks, '')));
                if (context.mounted) AppToast.success(context, message: 'Answer copied');
              },
            ),
            if (canRate) ...[
              AppIconButton(
                icon: AppIcons.thumbsUp,
                tooltip: 'Good answer',
                filled: false,
                color: message.rating == 1 ? c.success : c.textTertiary,
                onPressed: () => rate(1),
              ),
              AppIconButton(
                icon: AppIcons.thumbsDown,
                tooltip: 'Bad answer',
                filled: false,
                color: message.rating == -1 ? c.danger : c.textTertiary,
                onPressed: () => rate(-1),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _SourceChip extends StatelessWidget {
  final ChatSource source;
  final VoidCallback onTap;

  const _SourceChip({required this.source, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final opens = source.cardSlug != null || source.url != null;
    return AppSurface(
      onTap: opens ? onTap : null,
      borderRadius: AppDimensions.roundedXs,
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.p8, vertical: AppDimensions.p4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(source.cardSlug != null ? AppIcons.card : AppIcons.guide, size: AppDimensions.iconXs, color: c.textTertiary),
          const SizedBox(width: AppDimensions.p6),
          Flexible(
            child: Text(source.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
          ),
          const SizedBox(width: AppDimensions.p6),
          Text('${source.number}', style: context.text.labelSmall!.copyWith(color: c.accent)),
        ],
      ),
    );
  }
}
