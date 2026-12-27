import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../constants/app_assets.dart';
import '../constants/app_dimensions.dart';
import '../constants/app_icons.dart';
import '../utils/context_ext.dart';

/// Decorative only. The adjacent title and actions describe the state.
class AppIllustration extends StatelessWidget {
  final String asset;
  final IconData fallback;
  final double height;
  final bool repeat;

  const AppIllustration({
    super.key,
    required this.asset,
    required this.fallback,
    this.height = AppDimensions.illustrationHeight,
    this.repeat = false,
  });

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final availableHeight =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    final displayHeight = availableHeight < AppDimensions.shortScreenHeight
        ? min(height, AppDimensions.compactIllustrationHeight)
        : height;
    return ExcludeSemantics(
      child: SizedBox(
        height: displayHeight,
        width: displayHeight * AppDimensions.illustrationAspectRatio,
        child: Lottie.asset(
          asset,
          fit: BoxFit.contain,
          key: ValueKey(asset),
          repeat: repeat && !still,
          controller: still ? const AlwaysStoppedAnimation<double>(1) : null,
          errorBuilder: (context, error, stackTrace) => Icon(
            fallback,
            size: min(displayHeight, AppDimensions.avatarMd),
            color: context.colors.accent,
          ),
        ),
      ),
    );
  }
}

/// Indeterminate progress in tight spaces. Inherit the button foreground
/// so the same animation also works over gold and destructive actions.
class LoadingDots extends StatelessWidget {
  final Color color;
  final String label;
  final double height;

  const LoadingDots({
    super.key,
    required this.color,
    this.label = 'Loading',
    this.height = AppDimensions.iconMd,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      liveRegion: true,
      child: ColorFiltered(
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        child: AppIllustration(
          asset: AppAssets.loadingDots,
          fallback: AppIcons.refresh,
          height: height,
          repeat: true,
        ),
      ),
    );
  }
}
