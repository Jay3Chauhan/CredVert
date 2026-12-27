import 'package:flutter/material.dart';

import '../constants/app_assets.dart';
import '../constants/app_dimensions.dart';
import '../constants/app_icons.dart';
import '../constants/app_strings.dart';
import '../utils/context_ext.dart';
import 'app_button.dart';
import 'app_illustration.dart';

/// Distinguish connection failures from other errors without parsing copy.
class ErrorStateView extends StatelessWidget {
  final String? title;
  final String message;
  final VoidCallback? onRetry;
  final bool networkError;
  final double bottomClearance;
  final bool shrinkWrap;

  const ErrorStateView({
    super.key,
    this.title,
    required this.message,
    this.onRetry,
    this.networkError = false,
    this.bottomClearance = 0,
    this.shrinkWrap = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottomClearance),
      child: Center(
        heightFactor: shrinkWrap ? 1 : null,
        child: SingleChildScrollView(
          primary: false,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppDimensions.stateMaxWidth),
            child: Padding(
              padding: const EdgeInsets.all(AppDimensions.p24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIllustration(
                    asset: networkError ? AppAssets.offline : AppAssets.loadError,
                    fallback: networkError ? AppIcons.offline : AppIcons.warning,
                    height: AppDimensions.compactIllustrationHeight,
                  ),
                  const SizedBox(height: AppDimensions.p14),
                  Text(
                    title ?? (networkError ? 'Couldn’t connect' : 'Couldn’t load this'),
                    style: context.text.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppDimensions.p6),
                  Text(message, style: context.text.bodyMedium, textAlign: TextAlign.center),
                  if (onRetry != null) ...[
                    const SizedBox(height: AppDimensions.p16),
                    AppButton.outline(
                      label: AppStrings.retry,
                      onPressed: onRetry,
                      icon: AppIcons.refresh,
                      compact: true,
                      expand: false,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
