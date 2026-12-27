import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_icons.dart';
import '../../../../core/utils/context_ext.dart';
import '../../../../core/utils/view_state.dart';
import '../../../../core/widgets/app_surface.dart';
import '../../../../core/widgets/state_views.dart';
import '../../data/content_repository.dart';
import '../../domain/content_models.dart';
import '../providers/help_provider.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelpScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => HelpProvider(context.read<ContentRepository>())..load(),
      child: const _HelpBody(),
    );
  }
}

class _HelpBody extends StatelessWidget {
  const _HelpBody();

  @override
  Widget build(BuildContext context) {
    final help = context.watch<HelpProvider>();
    final items = help.items;
    final topics = <String, List<FaqItem>>{};
    for (final item in items) {
      topics.putIfAbsent(item.topic, () => []).add(item);
    }

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: help.load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(pinned: true, title: Text('Help', style: context.text.titleMedium)),
            if (items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: switch (help.state) {
                  ViewState.loading => const LoadingStateView(label: 'Loading help…'),
                  ViewState.error => ErrorStateView(
                    message: help.error!,
                    networkError: help.networkError,
                    onRetry: help.load,
                  ),
                  _ => const EmptyStateView(
                    illustration: AppAssets.noResults,
                    icon: AppIcons.question,
                    title: 'No help articles yet',
                    message: 'Pull down to check again.',
                  ),
                },
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(context.gutter(), AppDimensions.p8, context.gutter(), AppDimensions.p32),
                sliver: SliverList.list(
                  children: [
                    if (help.state == ViewState.error)
                      RefreshFailureNotice(networkError: help.networkError, onRetry: help.load),
                    for (final entry in topics.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: AppDimensions.p12, bottom: AppDimensions.p8),
                        child: Text(_label(entry.key), style: context.text.titleSmall),
                      ),
                      AppSurface(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (final item in entry.value)
                              ExpansionTile(
                                title: Text(item.question, style: context.text.titleSmall),
                                childrenPadding: const EdgeInsets.fromLTRB(
                                  AppDimensions.p16,
                                  0,
                                  AppDimensions.p16,
                                  AppDimensions.p14,
                                ),
                                children: [
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(item.answer, style: context.text.bodyMedium),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _label(String topic) {
    if (topic.isEmpty) return 'General';
    return topic[0].toUpperCase() + topic.substring(1);
  }
}
