import '../../domain/entities/chat.dart';

typedef Json = Map<String, dynamic>;

/// JSON to assistant entities, and back for what the app sends.
class ChatJson {
  const ChatJson._();

  static List<T> _list<T>(dynamic value, T Function(Json json) parse) =>
      [for (final item in value as List? ?? const []) parse(item as Json)];

  static List<String> _strings(dynamic value) => (value as List? ?? const []).cast<String>();
  static List<int> _ints(dynamic value) =>
      [for (final n in value as List? ?? const []) (n as num).toInt()];
  static double? _double(dynamic value) => (value as num?)?.toDouble();
  static int? _int(dynamic value) => (value as num?)?.toInt();

  static AssistantStatus status(Json j) => AssistantStatus(
        enabled: j['enabled'] as bool? ?? false,
        maxMessageChars: _int(j['max_message_chars']) ?? 1000,
        suggestions: _strings(j['suggestions']),
        disclaimer: j['disclaimer'] as String? ?? '',
      );

  static ChatCard card(Json j) => ChatCard(
        id: _int(j['id'])!,
        slug: j['slug'] as String,
        name: j['name'] as String,
        bank: j['bank'] as String,
        imageUrl: j['image_url'] as String?,
        network: j['network'] as String?,
        renewalFee: _double(j['renewal_fee']),
        isLifetimeFree: j['lifetime_free'] as bool? ?? false,
        ratePercent: _double(j['rate_percent']),
        rateIsEstimate: j['rate_is_estimate'] as bool? ?? true,
        rateUpTo: _double(j['rate_up_to']),
        isBaseRate: (j['rate_label'] as String? ?? '').startsWith('Base'),
        estimatedReward: _double(j['estimated_reward']),
      );

  static ChatSource source(Json j) => ChatSource(
        number: _int(j['n'])!,
        title: j['title'] as String,
        cardSlug: j['card_slug'] as String?,
        url: j['url'] as String?,
      );

  static WalletFields fields(Json j) => WalletFields(
        nickname: j['nickname'] as String?,
        last4Digits: j['last_4_digits'] as String?,
        statementDay: _int(j['statement_day']),
        dueDay: _int(j['due_day']),
        anniversaryMonth: _int(j['anniversary_month']),
      );

  static Json fieldsToJson(WalletFields f) => {
        'nickname': f.nickname,
        'last_4_digits': f.last4Digits,
        'statement_day': f.statementDay,
        'due_day': f.dueDay,
        'anniversary_month': f.anniversaryMonth,
      };

  static ActionCard actionCard(Json j) => ActionCard(
        id: _int(j['id'])!,
        name: j['name'] as String,
        bank: j['bank'] as String,
        imageUrl: j['image_url'] as String?,
        network: j['network'] as String?,
        userCardId: _int(j['user_card_id']),
        nickname: j['nickname'] as String?,
        last4Digits: j['last_4_digits'] as String?,
      );

  static ActionItem _item(Json j) => ActionItem(
        card: j['card'] == null ? null : actionCard(j['card'] as Json),
        options: _list(j['options'], actionCard),
        fields: fields(j['fields'] as Json? ?? const {}),
        current: j['current'] == null ? null : fields(j['current'] as Json),
        note: j['note'] as String?,
      );

  static ActionStatus actionStatus(String value) => switch (value) {
        'proposed' => ActionStatus.proposed,
        'needs_card' => ActionStatus.needsCard,
        'needs_sign_in' => ActionStatus.needsSignIn,
        'done' => ActionStatus.done,
        'replaced' => ActionStatus.replaced,
        _ => ActionStatus.cancelled,
      };

  /// Null for an action this version of the app does not know.
  static ChatAction? action(Json? j) {
    final type = switch (j?['type']) {
      'wallet_add' => ActionType.walletAdd,
      'wallet_update' => ActionType.walletUpdate,
      'wallet_remove' => ActionType.walletRemove,
      'shortlist_add' => ActionType.shortlistAdd,
      'shortlist_remove' => ActionType.shortlistRemove,
      _ => null,
    };
    if (j == null || type == null) return null;
    return ChatAction(
      type: type,
      status: actionStatus(j['status'] as String),
      items: _list(j['items'], _item),
    );
  }

  static DueCard _dueCard(Json j) => DueCard(
        userCardId: _int(j['user_card_id'])!,
        card: actionCard(j['card'] as Json),
        statementDay: _int(j['statement_day']),
        dueDay: _int(j['due_day']),
        daysUntilDue: _int(j['days_until_due']),
      );

  static AnswerDetails details(Json j) => AnswerDetails(
        cards: _list(j['cards'], card),
        sources: _list(j['sources'], source),
        cited: _ints(j['cited']),
        suggestions: _strings(j['suggestions']),
        notices: _strings(j['notices']),
        action: action(j['action'] as Json?),
        wallet: _list(j['wallet'], _dueCard),
        needsWallet: j['needs_wallet'] as bool? ?? false,
      );

  static AnswerStarted started(Json j) {
    final updated = j['updated_action'] as Json?;
    return AnswerStarted(
      conversationId: j['conversation_id'] as String,
      details: details(j),
      updatedMessageId: _int(updated?['message_id']),
      updatedStatus: updated == null ? null : actionStatus(updated['status'] as String),
    );
  }

  static AnswerFinished finished(Json j) => AnswerFinished(
        messageId: _int(j['message_id']),
        cited: _ints(j['cited']),
        suggestions: _strings(j['suggestions']),
        notices: _strings(j['notices']),
      );

  static ChatSummary summary(Json j) => ChatSummary(
        id: j['id'] as String,
        title: j['title'] as String,
        updatedAt: DateTime.parse(j['updated_at'] as String).toLocal(),
      );

  static List<ChatMessage> messages(Json chat, {required int firstKey}) {
    var question = '';
    var key = firstKey;
    return _list(chat['messages'], (j) {
      final isUser = j['role'] == 'user';
      final text = j['content'] as String;
      if (isUser) question = text;
      return ChatMessage(
        key: key++,
        isUser: isUser,
        question: question,
        text: text,
        state: MessageState.done,
        serverId: _int(j['id']),
        conversationId: chat['id'] as String,
        rating: _int(j['rating']),
        details: details(j),
      );
    });
  }
}
