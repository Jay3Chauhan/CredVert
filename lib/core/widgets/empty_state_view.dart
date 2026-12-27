import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../constants/app_dimensions.dart';
import '../constants/app_icons.dart';
import '../utils/context_ext.dart';
import 'app_button.dart';
import 'app_illustration.dart';
import 'app_surface.dart';

/// Keep the empty state centered above the floating tab bar. Putting the
/// clearance inside the sliver also leaves room to scroll on short screens.
class TabEmptyState extends StatelessWidget {
  final EmptyStateView child;
  final double extraClearance;

  const TabEmptyState({
    super.key,
    required this.child,
    this.extraClearance = 0,
  });

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: context.navClearance + extraClearance),
        child: child,
      ),
    );
  }
}

class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String? illustration;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const EmptyStateView({
    super.key,
    required this.icon,
    this.illustration,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final still = MediaQuery.disableAnimationsOf(context);
    final halo = IconHalo(
      icon: icon,
      size: AppDimensions.avatarLg,
      iconSize: AppDimensions.iconLg,
      circle: true,
    );
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (illustration case final asset?)
          AppIllustration(asset: asset, fallback: icon)
        else if (still)
          halo
        else
          halo.animate().scale(
            begin: const Offset(0.8, 0.8),
            duration: AppDimensions.mediumAnim,
            curve: Curves.easeOutBack,
          ),
        const SizedBox(height: AppDimensions.p16),
        Text(
          title,
          style: context.text.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppDimensions.p6),
        Text(
          message,
          style: context.text.bodyMedium!.copyWith(color: c.textSecondary),
          textAlign: TextAlign.center,
        ),
        if (actionLabel != null) ...[
          const SizedBox(height: AppDimensions.p20),
          AppButton(
            label: actionLabel!,
            onPressed: onAction,
            expand: false,
            icon: AppIcons.add,
          ),
        ],
        if (secondaryLabel != null) ...[
          const SizedBox(height: AppDimensions.p8),
          AppButton.ghost(label: secondaryLabel!, onPressed: onSecondary),
        ],
      ],
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppDimensions.stateMaxWidth,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.p24),
          child: still || illustration != null
              ? content
              : content
                    .animate()
                    .fadeIn(duration: AppDimensions.mediumAnim)
                    .slideY(begin: 0.04, end: 0),
        ),
      ),
    );
  }
}
