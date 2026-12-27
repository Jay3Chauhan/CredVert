import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_icons.dart';
import '../../../../core/utils/context_ext.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_surface.dart';
import '../../domain/entities/chat.dart';
import '../providers/assistant_provider.dart';
import '../screens/assistant_screen.dart';

/// Hidden until the server says the assistant is on.
bool _isAvailable(BuildContext context) =>
    context.select<AssistantProvider?, bool>((p) => p?.isAvailable ?? false);

/// The way in from the home screen.
class AskAssistantBar extends StatelessWidget {
  const AskAssistantBar({super.key});

  @override
  Widget build(BuildContext context) {
    if (!_isAvailable(context)) return const SizedBox.shrink();
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppDimensions.p12),
      child: Semantics(
        button: true,
        child: AppSurface(
          tone: SurfaceTone.accent,
          onTap: () => AssistantScreen.open(context),
          padding: const EdgeInsets.all(AppDimensions.p12),
          child: Row(
            children: [
              const IconHalo(icon: AppIcons.sparkles, circle: true),
              const SizedBox(width: AppDimensions.p12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ask the assistant', style: context.text.titleSmall),
                    Text('Compare cards, add yours, or see what is due', style: context.text.bodySmall),
                  ],
                ),
              ),
              Icon(AppIcons.chevronRight, size: AppDimensions.iconSm, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the assistant with a card already chosen.
class AskAboutCardButton extends StatelessWidget {
  final int cardId;
  final String name;

  const AskAboutCardButton({super.key, required this.cardId, required this.name});

  @override
  Widget build(BuildContext context) {
    if (!_isAvailable(context)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppDimensions.p12),
      child: AppButton.tonal(
        label: 'Ask about this card',
        icon: AppIcons.sparkles,
        onPressed: () => AssistantScreen.open(context, about: ChatFocus(cardId, name)),
      ),
    );
  }
}

/// Small button for app bars.
class AskIconButton extends StatelessWidget {
  const AskIconButton({super.key});

  @override
  Widget build(BuildContext context) {
    if (!_isAvailable(context)) return const SizedBox.shrink();
    return AppIconButton(
      icon: AppIcons.sparkles,
      tooltip: 'Ask the assistant',
      color: context.colors.accent,
      onPressed: () => AssistantScreen.open(context),
    );
  }
}
