import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_icons.dart';
import '../../../../core/utils/app_toast.dart';
import '../../../../core/utils/context_ext.dart';
import '../../../../core/utils/view_state.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/chat.dart';
import '../providers/assistant_provider.dart';

Future<void> showChatHistory(BuildContext context) {
  context.read<AssistantProvider>().loadHistory();
  return showAppSheet<void>(context, builder: (_) => const _HistorySheet());
}

class _HistorySheet extends StatelessWidget {
  const _HistorySheet();

  static String _when(DateTime time) {
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(time.year, time.month, time.day)).inDays;
    if (days <= 0) return 'Today, ${DateFormat.jm().format(time)}';
    if (days == 1) return 'Yesterday';
    return DateFormat('d MMM').format(time);
  }

  Future<void> _open(BuildContext context, ChatSummary chat) async {
    final error = await context.read<AssistantProvider>().openChat(chat.id);
    if (!context.mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      AppToast.error(context, message: error);
    }
  }

  Future<void> _delete(BuildContext context, ChatSummary chat) async {
    final confirmed = await showConfirmSheet(
      context,
      title: 'Delete this chat?',
      message: '“${chat.title}” cannot be brought back.',
      confirmLabel: 'Delete',
      icon: AppIcons.delete,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final error = await context.read<AssistantProvider>().deleteChat(chat.id);
    if (error != null && context.mounted) AppToast.error(context, message: error);
  }

  @override
  Widget build(BuildContext context) {
    final assistant = context.watch<AssistantProvider>();
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHeader(title: 'Your chats', subtitle: 'Kept for 90 days'),
          Flexible(
            child: switch (assistant.historyState) {
              ViewState.initial || ViewState.loading => const Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppDimensions.p20),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [SkeletonRow(), SkeletonRow(), SkeletonRow()]),
                ),
              ViewState.error => ErrorStateView(
                  message: 'Your chats could not be loaded.',
                  onRetry: assistant.loadHistory,
                ),
              ViewState.empty => const EmptyStateView(
                  icon: AppIcons.history,
                  title: 'No chats yet',
                  message: 'Questions you ask while signed in are kept here.',
                ),
              ViewState.loaded || ViewState.refreshing => ListView.builder(
                  shrinkWrap: true,
                  itemCount: assistant.history.length,
                  itemBuilder: (_, i) {
                    final chat = assistant.history[i];
                    return ListTile(
                      selected: chat.id == assistant.conversationId,
                      selectedTileColor: context.colors.tint(context.colors.accent),
                      contentPadding: const EdgeInsets.only(left: AppDimensions.p20, right: AppDimensions.p8),
                      title: Text(
                        chat.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall,
                      ),
                      subtitle: Text(_when(chat.updatedAt), style: context.text.bodySmall),
                      trailing: AppIconButton(
                        icon: AppIcons.delete,
                        tooltip: 'Delete chat',
                        filled: false,
                        color: context.colors.textTertiary,
                        onPressed: () => _delete(context, chat),
                      ),
                      onTap: () => _open(context, chat),
                    );
                  },
                ),
            },
          ),
          const Divider(height: 1),
          SwitchListTile(
            value: assistant.sharesWallet,
            onChanged: assistant.setSharesWallet,
            contentPadding: const EdgeInsets.symmetric(horizontal: AppDimensions.p20),
            title: Text('AI may see my card names', style: context.text.titleSmall),
            subtitle: Text('Never the digits, nicknames or dates', style: context.text.bodySmall),
          ),
          const SizedBox(height: AppDimensions.p12),
        ],
      ),
    );
  }
}
