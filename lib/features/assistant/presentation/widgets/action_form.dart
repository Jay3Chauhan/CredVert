import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_icons.dart';
import '../../../../core/utils/app_toast.dart';
import '../../../../core/utils/context_ext.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_illustration.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/app_surface.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/card_thumb.dart';
import '../../../wallet/domain/entities/user_card.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../../wallet/presentation/widgets/edit_card_sheet.dart';
import '../../domain/entities/chat.dart';
import '../providers/assistant_provider.dart';
import 'answer_lists.dart';

/// A change the assistant proposes. The user can edit it, and only the user
/// can confirm it.
class ActionForm extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback onSignIn;

  const ActionForm({super.key, required this.message, required this.onSignIn});

  static (IconData, String, String, String) _words(ActionType type) => switch (type) {
        ActionType.walletAdd => (AppIcons.add, 'Add to your wallet', 'Add card', 'Added to your wallet'),
        ActionType.walletUpdate => (AppIcons.edit, 'Update your card', 'Save changes', 'Changes saved'),
        ActionType.walletRemove =>
          (AppIcons.delete, 'Remove from your wallet', 'Remove card', 'Removed from your wallet'),
        ActionType.shortlistAdd => (AppIcons.bookmark, 'Save for later', 'Save card', 'Saved to your shortlist'),
        ActionType.shortlistRemove =>
          (AppIcons.delete, 'Remove from shortlist', 'Remove', 'Removed from your shortlist'),
      };

  Future<void> _decide(BuildContext context, {required bool confirm}) async {
    final error = await context.read<AssistantProvider>().decide(message, confirm: confirm);
    if (error != null && context.mounted) AppToast.error(context, message: error);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final action = message.details.action!;
    if (action.status == ActionStatus.replaced || (action.isOpen && action.items.isEmpty)) {
      return const SizedBox.shrink();
    }
    if (action.status == ActionStatus.cancelled) {
      return Text('Cancelled. Nothing was changed.', style: context.text.bodySmall);
    }

    final (icon, title, confirm, finished) = _words(action.type);
    final done = action.status == ActionStatus.done;
    final saving = context.select<AssistantProvider, bool>((p) => p.isSaving(message));
    final many = action.type == ActionType.walletAdd && action.items.length > 1;

    return AppSurface(
      tone: done ? SurfaceTone.base : SurfaceTone.outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _ActionIcon(icon: icon, done: done),
              const SizedBox(width: AppDimensions.p8),
              Expanded(
                child: Text(
                  done ? finished : title,
                  style: context.text.labelLarge!.copyWith(color: done ? c.success : c.accent),
                ),
              ),
            ],
          ),
          for (final (index, item) in action.items.indexed) ...[
            const SizedBox(height: AppDimensions.p14),
            item.card == null
                ? _CardChoice(message: message, index: index)
                : _ChosenCard(message: message, index: index, editable: action.isOpen && action.type.hasDetails),
          ],
          if (action.isOpen) ...[
            const SizedBox(height: AppDimensions.p16),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: many ? 'Add ${action.items.length} cards' : confirm,
                    variant: action.type == ActionType.walletRemove
                        ? AppButtonVariant.danger
                        : AppButtonVariant.primary,
                    isLoading: saving,
                    onPressed: action.isReady ? () => _decide(context, confirm: true) : null,
                  ),
                ),
                const SizedBox(width: AppDimensions.p8),
                AppButton.outline(
                  label: 'Cancel',
                  expand: false,
                  onPressed: saving ? null : () => _decide(context, confirm: false),
                ),
              ],
            ),
          ],
          if (action.status == ActionStatus.needsSignIn) ...[
            const SizedBox(height: AppDimensions.p16),
            AppButton(label: 'Sign in to continue', icon: AppIcons.user, onPressed: onSignIn),
          ],
          if (done && action.type == ActionType.walletAdd) _VaultOffer(items: action.items),
        ],
      ),
    );
  }
}

/// Only play the confirmation when an open action changes in this chat.
/// Scrolling back to a completed action or opening history shows a still check.
class _ActionIcon extends StatefulWidget {
  final IconData icon;
  final bool done;

  const _ActionIcon({required this.icon, required this.done});

  @override
  State<_ActionIcon> createState() => _ActionIconState();
}

class _ActionIconState extends State<_ActionIcon> {
  bool _animateConfirmation = false;

  @override
  void didUpdateWidget(_ActionIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.done != widget.done) _animateConfirmation = widget.done;
  }

  @override
  Widget build(BuildContext context) {
    if (_animateConfirmation) {
      return const AppIllustration(
        asset: AppAssets.assistantConfirmed,
        fallback: AppIcons.checkCircle,
        height: AppDimensions.iconMd,
      );
    }
    return SizedBox(
      width: AppDimensions.iconMd * AppDimensions.illustrationAspectRatio,
      child: Icon(
        widget.done ? AppIcons.checkCircle : widget.icon,
        size: AppDimensions.iconMd,
        color: widget.done ? context.colors.success : context.colors.accent,
      ),
    );
  }
}

/// Several cards match, so the user picks one.
class _CardChoice extends StatelessWidget {
  final ChatMessage message;
  final int index;

  const _CardChoice({required this.message, required this.index});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final option in message.details.action!.items[index].options)
          Padding(
            padding: const EdgeInsets.only(bottom: AppDimensions.p8),
            child: AppSurface(
              tone: SurfaceTone.alt,
              padding: const EdgeInsets.all(AppDimensions.p10),
              borderRadius: AppDimensions.roundedMd,
              onTap: () => context.read<AssistantProvider>().editItem(message, index, card: option),
              child: _CardRow(
                card: option,
                subtitle: option.last4Digits == null ? option.bank : '•• ${option.last4Digits}',
              ),
            ),
          ),
      ],
    );
  }
}

class _CardRow extends StatelessWidget {
  final ActionCard card;
  final String subtitle;

  const _CardRow({required this.card, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CardThumb(cardName: card.name, bankName: card.bank, network: card.network, imageUrl: card.imageUrl),
        const SizedBox(width: AppDimensions.p12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(card.label, style: context.text.titleSmall),
              const SizedBox(height: AppDimensions.p2),
              Text(subtitle, style: context.text.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChosenCard extends StatelessWidget {
  final ChatMessage message;
  final int index;
  final bool editable;

  const _ChosenCard({required this.message, required this.index, required this.editable});

  @override
  Widget build(BuildContext context) {
    final item = message.details.action!.items[index];
    final card = item.card!;
    final digits = item.fields.last4Digits ?? card.last4Digits;
    final subtitle = [
      digits == null ? card.bank : '•• $digits',
      if (item.fields.dueDay != null) 'due on the ${ordinal(item.fields.dueDay!)}',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CardRow(card: card, subtitle: subtitle),
        if (item.note != null) ...[
          const SizedBox(height: AppDimensions.p8),
          Text(item.note!, style: context.text.bodySmall!.copyWith(color: context.colors.warning)),
        ],
        if (editable) ...[
          if (item.options.length > 1) ...[
            const SizedBox(height: AppDimensions.p12),
            _PickField(
              label: 'Version of this card',
              value: card.name,
              onTap: () => _pickVersion(context, item),
            ),
          ],
          const SizedBox(height: AppDimensions.p12),
          _DetailFields(
            key: ValueKey('${message.key}-$index'),
            item: item,
            onChanged: (fields) => context.read<AssistantProvider>().editItem(message, index, fields: fields),
          ),
        ],
      ],
    );
  }

  Future<void> _pickVersion(BuildContext context, ActionItem item) async {
    final provider = context.read<AssistantProvider>();
    final picked = await showAppSheet<ActionCard>(
      context,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: AppDimensions.p20),
        children: [
          const SheetHeader(title: 'Which version do you have?', subtitle: 'The network is printed on the card'),
          for (final option in item.options)
            ListTile(
              title: Text(option.name, style: ctx.text.titleSmall),
              trailing: option.id == item.card!.id ? Icon(AppIcons.check, color: ctx.colors.accent) : null,
              onTap: () => Navigator.of(ctx).pop(option),
            ),
        ],
      ),
    );
    if (picked != null) provider.editItem(message, index, card: picked);
  }
}

/// Last 4 digits, nickname and days. There is no field for a full number or
/// CVV on purpose: those go straight to the vault, never through the chat.
class _DetailFields extends StatefulWidget {
  final ActionItem item;
  final ValueChanged<WalletFields> onChanged;

  const _DetailFields({super.key, required this.item, required this.onChanged});

  @override
  State<_DetailFields> createState() => _DetailFieldsState();
}

/// Owns the text controllers.
class _DetailFieldsState extends State<_DetailFields> {
  late final _digits = TextEditingController(text: widget.item.fields.last4Digits);
  late final _nickname = TextEditingController(text: widget.item.fields.nickname);

  WalletFields get _fields => widget.item.fields;

  @override
  void dispose() {
    _digits.dispose();
    _nickname.dispose();
    super.dispose();
  }

  void _change({int? Function()? statementDay, int? Function()? dueDay}) {
    String? filled(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    widget.onChanged(
      WalletFields(
        nickname: filled(_nickname),
        last4Digits: filled(_digits),
        statementDay: statementDay == null ? _fields.statementDay : statementDay(),
        dueDay: dueDay == null ? _fields.dueDay : dueDay(),
        anniversaryMonth: _fields.anniversaryMonth,
      ),
    );
  }

  Future<void> _pickDay(String title, int? selected, ValueChanged<int?> onPicked) async {
    // 0 means "not set". Closing the sheet returns null and changes nothing.
    final day = await showAppSheet<int>(context, builder: (_) => _DaySheet(title: title, selected: selected));
    if (day != null && mounted) onPicked(day == 0 ? null : day);
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.item.current;
    String day(int? value, int? saved) =>
        value != null ? ordinal(value) : (saved != null ? '${ordinal(saved)} (now)' : 'Not set');
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                controller: _digits,
                label: 'Last 4 digits',
                hint: current?.last4Digits ?? 'Optional',
                compact: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                onChanged: (_) => _change(),
              ),
            ),
            const SizedBox(width: AppDimensions.p12),
            Expanded(
              child: AppTextField(
                controller: _nickname,
                label: 'Nickname',
                hint: current?.nickname ?? 'Optional',
                compact: true,
                maxLength: 40,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => _change(),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.p12),
        Row(
          children: [
            Expanded(
              child: _PickField(
                label: 'Statement day',
                value: day(_fields.statementDay, current?.statementDay),
                onTap: () => _pickDay(
                  'When is the bill made?',
                  _fields.statementDay,
                  (d) => _change(statementDay: () => d),
                ),
              ),
            ),
            const SizedBox(width: AppDimensions.p12),
            Expanded(
              child: _PickField(
                label: 'Payment due day',
                value: day(_fields.dueDay, current?.dueDay),
                onTap: () => _pickDay('When is payment due?', _fields.dueDay, (d) => _change(dueDay: () => d)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Looks like a text field, opens a sheet.
class _PickField extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _PickField({required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '$label, $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.text.labelMedium),
          const SizedBox(height: AppDimensions.p6),
          AppSurface(
            tone: SurfaceTone.alt,
            borderRadius: AppDimensions.roundedSm,
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.p12, vertical: AppDimensions.p10),
            onTap: onTap,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyLarge!.copyWith(color: c.textPrimary),
                  ),
                ),
                Icon(AppIcons.chevronDown, size: AppDimensions.iconSm, color: c.textTertiary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DaySheet extends StatelessWidget {
  final String title;
  final int? selected;

  const _DaySheet({required this.title, required this.selected});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(title: title, subtitle: 'Day of the month'),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.p16),
          children: [
            for (var day = 1; day <= 31; day++)
              Semantics(
                button: true,
                selected: day == selected,
                child: PressableScale(
                  onTap: () => Navigator.of(context).pop(day),
                  child: Container(
                    margin: const EdgeInsets.all(AppDimensions.p2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: day == selected ? c.accent : c.surfaceAlt,
                    ),
                    child: Text(
                      '$day',
                      style: context.text.titleSmall!.copyWith(color: day == selected ? c.onAccent : c.textPrimary),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(AppDimensions.p16),
          child: AppButton.outline(label: 'Not set', onPressed: () => Navigator.of(context).pop(0)),
        ),
      ],
    );
  }
}

/// After a card is added, offers to keep its full number in the phone's vault.
class _VaultOffer extends StatelessWidget {
  final List<ActionItem> items;
  const _VaultOffer({required this.items});

  @override
  Widget build(BuildContext context) {
    final ids = {for (final item in items) item.card?.userCardId};
    final card = context.select<WalletProvider, UserCard?>(
      (w) => w.cards.where((card) => ids.contains(card.id) && !card.hasVaultDetails).firstOrNull,
    );
    if (card == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppDimensions.p14),
      child: AppButton.tonal(
        label: 'Keep its full number on this phone',
        icon: AppIcons.lock,
        onPressed: () => showEditCardSheet(context, card),
      ),
    );
  }
}
