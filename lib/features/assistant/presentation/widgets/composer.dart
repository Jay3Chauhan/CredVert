import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_icons.dart';
import '../../../../core/utils/context_ext.dart';
import '../../../../core/utils/message_sanitizer.dart';
import '../../../../core/widgets/app_surface.dart';
import '../../domain/entities/chat.dart';
import '../providers/assistant_provider.dart';

/// The message box, with the card being asked about above it.
class Composer extends StatefulWidget {
  /// Returns false when the message was not sent, so its text is kept.
  final Future<bool> Function(String text) onSend;

  const Composer({super.key, required this.onSend});

  @override
  State<Composer> createState() => _ComposerState();
}

/// Owns the text controller.
class _ComposerState extends State<Composer> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text;
    if (text.trim().isEmpty || context.read<AssistantProvider>().isAnswering) return;
    if (await widget.onSend(text) && mounted) _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final focus = context.select<AssistantProvider, ChatFocus?>((p) => p.focus);
    final answering = context.select<AssistantProvider, bool>((p) => p.isAnswering);
    final maxLength = context.select<AssistantProvider, int>((p) => p.status?.maxMessageChars ?? 1000);

    return Container(
      padding: const EdgeInsets.all(AppDimensions.p6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppDimensions.roundedXl,
        border: Border.all(color: c.borderStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (focus != null) _FocusChip(focus: focus),
          ValueListenableBuilder(
            valueListenable: _text,
            builder: (_, value, _) => MessageSanitizer.hasSecrets(value.text)
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(AppDimensions.p12, AppDimensions.p6, AppDimensions.p12, 0),
                    child: Row(
                      children: [
                        Icon(AppIcons.shield, size: AppDimensions.iconSm, color: c.warning),
                        const SizedBox(width: AppDimensions.p8),
                        Expanded(
                          child: Text(
                            'Card numbers, CVV and expiry never leave this phone. Only the last 4 digits are sent.',
                            style: context.text.bodySmall!.copyWith(color: c.warning),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: maxLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  // Keeps the keyboard open for the next question.
                  onEditingComplete: () {},
                  cursorColor: c.accent,
                  style: context.text.bodyLarge!.copyWith(color: c.textPrimary),
                  decoration: InputDecoration(
                    hintText: focus == null ? 'Ask, or say “Add my HDFC Millennia”' : 'What is the yearly fee?',
                    counterText: '',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.p12,
                      vertical: AppDimensions.p12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppDimensions.p4),
              ValueListenableBuilder(
                valueListenable: _text,
                builder: (_, value, _) => _RoundButton(
                  icon: answering ? AppIcons.stop : AppIcons.send,
                  label: answering ? 'Stop' : 'Send',
                  onTap: answering
                      ? context.read<AssistantProvider>().stop
                      : value.text.trim().isEmpty
                          ? null
                          : _send,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FocusChip extends StatelessWidget {
  final ChatFocus focus;
  const _FocusChip({required this.focus});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.p6, AppDimensions.p4, AppDimensions.p6, 0),
      child: InputChip(
        avatar: Icon(AppIcons.card, size: AppDimensions.iconSm, color: c.accent),
        label: Text(focus.name, style: context.text.labelMedium!.copyWith(color: c.accent)),
        backgroundColor: c.tint(c.accent),
        side: BorderSide.none,
        deleteIcon: Icon(AppIcons.close, size: AppDimensions.iconSm, color: c.accent),
        deleteButtonTooltipMessage: 'Stop asking about this card',
        onDeleted: context.read<AssistantProvider>().clearFocus,
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _RoundButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: AnimatedOpacity(
        duration: AppDimensions.fastAnim,
        opacity: onTap == null ? 0.4 : 1,
        child: PressableScale(
          onTap: onTap,
          pressedScale: 0.9,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(icon, size: AppDimensions.iconMd, color: c.onAccent),
          ),
        ),
      ),
    );
  }
}
