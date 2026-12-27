import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_icons.dart';
import '../../../../core/utils/context_ext.dart';
import '../../../../core/utils/view_state.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../catalog/presentation/widgets/catalog_card_tile.dart';
import '../providers/shortlist_provider.dart';

class ShortlistScreen extends StatelessWidget {
  const ShortlistScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShortlistScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final shortlist = context.watch<ShortlistProvider>();
    final gutter = context.gutter();
    return Scaffold(
      appBar: AppBar(title: const Text('Shortlist')),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: shortlist.refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (shortlist.cards.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: switch (shortlist.state) {
                    ViewState.loading => const LoadingStateView(label: 'Loading shortlist…'),
                    ViewState.error => ErrorStateView(
                      message: shortlist.error!,
                      networkError: shortlist.networkError,
                      onRetry: shortlist.refresh,
                    ),
                    _ => const EmptyStateView(
                      illustration: AppAssets.shortlistEmpty,
                      icon: AppIcons.bookmark,
                      title: 'Nothing saved yet',
                      message: 'Bookmark cards you might apply for. Your wallet stays separate — those are cards you already hold.',
                    ),
                  },
                )
              else ...[
                if (shortlist.state == ViewState.error)
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    sliver: SliverToBoxAdapter(
                      child: RefreshFailureNotice(networkError: shortlist.networkError, onRetry: shortlist.refresh),
                    ),
                  ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter, AppDimensions.p12, gutter, AppDimensions.p32),
                  sliver: SliverList.separated(
                    itemCount: shortlist.cards.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppDimensions.p8),
                    itemBuilder: (_, i) => CatalogCardTile(card: shortlist.cards[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
