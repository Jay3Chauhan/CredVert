import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_icons.dart';
import '../../../../core/utils/context_ext.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_illustration.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/app_surface.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/entities/chat.dart';
import '../providers/assistant_provider.dart';
import '../widgets/chat_history_sheet.dart';
import '../widgets/composer.dart';
import '../widgets/message_view.dart';

class AssistantScreen extends StatelessWidget {
  const AssistantScreen({super.key});

  /// Opens the assistant. [about] makes the next questions mean that card.
  static Future<void> open(BuildContext context, {ChatFocus? about}) {
    final assistant = context.read<AssistantProvider>()..loadStatus();
    if (about != null) assistant.askAbout(about);
    return Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: AppDimensions.mediumAnim,
        reverseTransitionDuration: AppDimensions.mediumAnim,
        pageBuilder: (_, _, _) => const AssistantScreen(),
        transitionsBuilder: (_, a, s, child) => SharedAxisTransition(
          animation: a,
          secondaryAnimation: s,
          transitionType: SharedAxisTransitionType.vertical,
          child: child,
        ),
      ),
    );
  }

  /// Sends a question. The first one ever explains where it goes.
  Future<bool> _ask(BuildContext context, String text) async {
    final assistant = context.read<AssistantProvider>();
    if (!assistant.noticeSeen) {
      final agreed = await showConfirmSheet(
        context,
        icon: AppIcons.sparkles,
        title: 'Before you ask',
        message: 'The assistant is for adults. Your question may go to an AI provider, which may review it to '
            'improve its service. Answers can be wrong, so check with your bank.\n\n'
            'Never share a card number, OTP or password.',
        confirmLabel: 'I understand',
      );
      if (!agreed) return false;
      await assistant.acceptNotice();
    }
    assistant.send(text);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = context.select<AuthProvider, bool>((a) => a.isSignedIn);
    final hasMessages = context.select<AssistantProvider, bool>((p) => p.messages.isNotEmpty);
    final gutter = context.gutter();
    return Scaffold(
      appBar: AppBar(
        title: Text('Assistant', style: context.text.titleMedium),
        actions: [
          if (hasMessages)
            AppIconButton(
              icon: AppIcons.newChat,
              tooltip: 'New chat',
              onPressed: context.read<AssistantProvider>().newChat,
            ),
          if (signedIn) ...[
            const SizedBox(width: AppDimensions.p8),
            AppIconButton(
              icon: AppIcons.history,
              tooltip: 'Your chats',
              onPressed: () => showChatHistory(context),
            ),
          ],
          SizedBox(width: gutter),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: hasMessages
                  ? _MessageList(onAsk: (text) => _ask(context, text))
                  : _Welcome(onAsk: (text) => _ask(context, text)),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(gutter, AppDimensions.p4, gutter, AppDimensions.p8),
              child: Column(
                children: [
                  Composer(onSend: (text) => _ask(context, text)),
                  const SizedBox(height: AppDimensions.p6),
                  Text(
                    'Answers can be wrong. Check with your bank.',
                    style: context.text.labelSmall!.copyWith(letterSpacing: 0),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  final ValueChanged<String> onAsk;
  const _Welcome({required this.onAsk});

  static IconData _icon(String text) {
    final t = text.toLowerCase();
    if (t.startsWith('add ')) return AppIcons.add;
    if (t.contains('compare')) return AppIcons.compare;
    if (t.contains('due') || t.contains('payment')) return AppIcons.calendar;
    return AppIcons.search;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final still = MediaQuery.disableAnimationsOf(context);
    final suggestions = context.select<AssistantProvider, List<String>?>((p) => p.status?.suggestions);
    return ListView(
      padding: EdgeInsets.symmetric(horizontal: context.gutter(), vertical: AppDimensions.p24),
      children: [
        const Center(
          child: AppIllustration(
            asset: AppAssets.assistantWelcome,
            fallback: AppIcons.sparkles,
            height: AppDimensions.compactIllustrationHeight,
          ),
        ),
        const SizedBox(height: AppDimensions.p12),
        Text('Which card should you use?', style: context.text.displaySmall, textAlign: TextAlign.center),
        const SizedBox(height: AppDimensions.p8),
        Text(
          'Compare Indian credit cards, add a card to your wallet, or check when a payment is due.',
          style: context.text.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppDimensions.p24),
        if (suggestions == null)
          for (var i = 0; i < 4; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: AppDimensions.p10),
              child: SkeletonBox(height: 54),
            )
        else
          for (final (i, text) in suggestions.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.p10),
              child: AppSurface(
                onTap: () => onAsk(text),
                child: Row(
                  children: [
                    Icon(_icon(text), size: AppDimensions.iconMd, color: c.accent),
                    const SizedBox(width: AppDimensions.p12),
                    Expanded(child: Text(text, style: context.text.titleSmall)),
                  ],
                ),
              ),
            ).animate(autoPlay: !still, value: still ? 1 : null).fadeIn(
              delay: AppDimensions.staggerStep * i,
              duration: AppDimensions.mediumAnim,
            ),
      ],
    );
  }
}

class _MessageList extends StatefulWidget {
  final ValueChanged<String> onAsk;
  const _MessageList({required this.onAsk});

  @override
  State<_MessageList> createState() => _MessageListState();
}

/// Owns the scroll controller. Follows the answer down as it is written,
/// unless the reader has scrolled up.
class _MessageListState extends State<_MessageList> {
  final _scroll = ScrollController();
  final _isAtEnd = ValueNotifier(true);
  late final AssistantProvider _assistant = context.read<AssistantProvider>();
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _isAtEnd.value = _scroll.position.extentAfter < 80);
    _assistant.addListener(_follow);
    _follow();
  }

  @override
  void dispose() {
    _assistant.removeListener(_follow);
    _scroll.dispose();
    _isAtEnd.dispose();
    super.dispose();
  }

  void _follow() {
    final count = _assistant.messages.length;
    final asked = count > _count;
    _count = count;
    if (asked || _isAtEnd.value) WidgetsBinding.instance.addPostFrameCallback((_) => _toEnd());
  }

  void _toEnd() {
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  @override
  Widget build(BuildContext context) {
    final count = context.select<AssistantProvider, int>((p) => p.messages.length);
    final gutter = context.gutter();
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        ListView.separated(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(gutter, AppDimensions.p12, gutter, AppDimensions.p24),
          itemCount: count,
          separatorBuilder: (_, _) => const SizedBox(height: AppDimensions.p20),
          // Only the message that changed is rebuilt while an answer is written.
          itemBuilder: (_, i) => Selector<AssistantProvider, ChatMessage?>(
            selector: (_, p) => i < p.messages.length ? p.messages[i] : null,
            builder: (_, message, _) => message == null
                ? const SizedBox.shrink()
                : message.isUser
                    ? UserMessage(key: ValueKey(message.key), text: message.text)
                    : AssistantMessage(
                        key: ValueKey(message.key),
                        message: message,
                        isLast: i == count - 1,
                        onAsk: widget.onAsk,
                      ),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: _isAtEnd,
          builder: (_, atEnd, _) => atEnd
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: AppDimensions.p8),
                  child: AppIconButton(
                    icon: AppIcons.chevronDown,
                    tooltip: 'Go to the latest message',
                    onPressed: _toEnd,
                  ),
                ),
        ),
      ],
    );
  }
}
