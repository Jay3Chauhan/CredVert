import 'package:flutter/material.dart';

import '../constants/app_assets.dart';
import '../constants/app_dimensions.dart';
import '../constants/app_icons.dart';
import '../utils/context_ext.dart';
import 'app_illustration.dart';
import 'app_surface.dart';

export 'empty_state_view.dart';
export 'error_state_view.dart';

class LoadingStateView extends StatelessWidget {
  final String label;
  const LoadingStateView({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppIllustration(
              asset: AppAssets.loadingCards,
              fallback: AppIcons.refresh,
              height: AppDimensions.compactIllustrationHeight,
              repeat: true,
            ),
            const SizedBox(height: AppDimensions.p12),
            Text(label, style: context.text.bodyMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Thin inline banner, e.g. for offline / cached data notices.
class InlineNotice extends StatelessWidget {
  final IconData icon;
  final String? illustration;
  final String message;
  final Color? color;
  final VoidCallback? onTap;

  const InlineNotice({super.key, required this.icon, required this.message, this.illustration, this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = color ?? c.info;
    return AppSurface(
      tone: SurfaceTone.accent,
      tintColor: tone,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.p12, vertical: AppDimensions.p10),
      borderRadius: AppDimensions.roundedMd,
      child: Row(
        children: [
          if (illustration case final asset?)
            AppIllustration(asset: asset, fallback: icon, height: AppDimensions.iconLg)
          else
            Icon(icon, size: AppDimensions.iconSm, color: tone),
          const SizedBox(width: AppDimensions.p10),
          Expanded(
            child: Text(message, style: context.text.bodySmall!.copyWith(color: c.textSecondary)),
          ),
        ],
      ),
    );
  }
}

/// Refresh failed, but the last successful response is still usable.
class RefreshFailureNotice extends StatelessWidget {
  final bool networkError;
  final VoidCallback onRetry;

  const RefreshFailureNotice({super.key, required this.networkError, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return InlineNotice(
      icon: networkError ? AppIcons.offline : AppIcons.warning,
      illustration: networkError ? AppAssets.offlineMark : AppAssets.alert,
      message: 'Couldn’t refresh. Showing previous results. Tap to retry.',
      color: context.colors.warning,
      onTap: onRetry,
    );
  }
}
