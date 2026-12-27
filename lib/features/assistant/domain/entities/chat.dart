/// Entities for the AI assistant. All immutable.
library;

class AssistantStatus {
  final bool enabled;
  final int maxMessageChars;
  final List<String> suggestions;
  final String disclaimer;

  const AssistantStatus({
    required this.enabled,
    required this.maxMessageChars,
    required this.suggestions,
    required this.disclaimer,
  });
}

/// The card a question is about, set from a card's page.
class ChatFocus {
  final int cardId;
  final String name;

  const ChatFocus(this.cardId, this.name);
}

/// A catalog card in an answer. A null fee means unknown, not free.
class ChatCard {
  final int id;
  final String slug;
  final String name;
  final String bank;
  final String? imageUrl;
  final String? network;
  final double? renewalFee;
  final bool isLifetimeFree;
  final double? ratePercent;
  final bool rateIsEstimate;

  /// Set when better rates exist but the data does not say on which spends.
  final double? rateUpTo;
  final bool isBaseRate;
  final double? estimatedReward;

  const ChatCard({
    required this.id,
    required this.slug,
    required this.name,
    required this.bank,
    this.imageUrl,
    this.network,
    this.renewalFee,
    this.isLifetimeFree = false,
    this.ratePercent,
    this.rateIsEstimate = true,
    this.rateUpTo,
    this.isBaseRate = false,
    this.estimatedReward,
  });
}

class ChatSource {
  final int number;
  final String title;
  final String? cardSlug;
  final String? url;

  const ChatSource({required this.number, required this.title, this.cardSlug, this.url});
}

/// What the wallet keeps about a card. Never a full number, CVV or expiry.
class WalletFields {
  final String? nickname;
  final String? last4Digits;
  final int? statementDay;
  final int? dueDay;
  final int? anniversaryMonth;

  const WalletFields({
    this.nickname,
    this.last4Digits,
    this.statementDay,
    this.dueDay,
    this.anniversaryMonth,
  });

  bool get isEmpty =>
      nickname == null &&
      last4Digits == null &&
      statementDay == null &&
      dueDay == null &&
      anniversaryMonth == null;
}

/// A card in a proposed change. [userCardId] is set when it is in the wallet.
class ActionCard {
  final int id;
  final String name;
  final String bank;
  final String? imageUrl;
  final String? network;
  final int? userCardId;
  final String? nickname;
  final String? last4Digits;

  const ActionCard({
    required this.id,
    required this.name,
    required this.bank,
    this.imageUrl,
    this.network,
    this.userCardId,
    this.nickname,
    this.last4Digits,
  });

  String get label => nickname ?? name;
}

class ActionItem {
  /// Null when the user must pick one of the [options].
  final ActionCard? card;
  final List<ActionCard> options;
  final WalletFields fields;
  final WalletFields? current;
  final String? note;

  const ActionItem({
    this.card,
    this.options = const [],
    this.fields = const WalletFields(),
    this.current,
    this.note,
  });

  ActionItem copyWith({ActionCard? card, WalletFields? fields}) => ActionItem(
        card: card ?? this.card,
        options: options,
        fields: fields ?? this.fields,
        current: current,
        note: note,
      );
}

enum ActionType {
  walletAdd,
  walletUpdate,
  walletRemove,
  shortlistAdd,
  shortlistRemove;

  bool get isWallet => this == walletAdd || this == walletUpdate || this == walletRemove;
  bool get hasDetails => this == walletAdd || this == walletUpdate;
}

enum ActionStatus { proposed, needsCard, needsSignIn, done, cancelled, replaced }

/// A change the assistant proposes. Nothing is saved until the user confirms.
class ChatAction {
  final ActionType type;
  final ActionStatus status;
  final List<ActionItem> items;

  const ChatAction({required this.type, required this.status, this.items = const []});

  bool get isOpen => status == ActionStatus.proposed || status == ActionStatus.needsCard;

  bool get isReady =>
      items.isNotEmpty &&
      items.every((i) => i.card != null && (i.fields.last4Digits?.length ?? 4) == 4) &&
      (type != ActionType.walletUpdate || items.any((i) => !i.fields.isEmpty));

  ChatAction copyWith({ActionStatus? status, List<ActionItem>? items}) =>
      ChatAction(type: type, status: status ?? this.status, items: items ?? this.items);
}

/// One of the user's own cards, with the days until its payment.
class DueCard {
  final int userCardId;
  final ActionCard card;
  final int? statementDay;
  final int? dueDay;
  final int? daysUntilDue;

  const DueCard({
    required this.userCardId,
    required this.card,
    this.statementDay,
    this.dueDay,
    this.daysUntilDue,
  });
}

/// Everything shown around an answer's text.
class AnswerDetails {
  final List<ChatCard> cards;
  final List<ChatSource> sources;
  final List<int> cited;
  final List<String> suggestions;
  final List<String> notices;
  final ChatAction? action;
  final List<DueCard> wallet;

  /// Answered from the wallet without AI. An AI answer needs permission.
  final bool needsWallet;

  const AnswerDetails({
    this.cards = const [],
    this.sources = const [],
    this.cited = const [],
    this.suggestions = const [],
    this.notices = const [],
    this.action,
    this.wallet = const [],
    this.needsWallet = false,
  });

  List<ChatSource> get usedSources => sources.where((s) => cited.contains(s.number)).toList();

  AnswerDetails copyWith({
    List<int>? cited,
    List<String>? suggestions,
    List<String>? notices,
    ChatAction? action,
  }) =>
      AnswerDetails(
        cards: cards,
        sources: sources,
        cited: cited ?? this.cited,
        suggestions: suggestions ?? this.suggestions,
        notices: notices ?? this.notices,
        action: action ?? this.action,
        wallet: wallet,
        needsWallet: needsWallet,
      );
}

enum MessageState { waiting, writing, done, stopped, failed }

class ChatMessage {
  /// Unique on this phone. The server's id is [serverId].
  final int key;
  final bool isUser;
  final String text;
  final MessageState state;
  final String? error;
  final bool networkError;

  /// The question this message answers.
  final String question;
  final int? serverId;
  final String? conversationId;
  final int? rating;
  final AnswerDetails details;

  const ChatMessage({
    required this.key,
    required this.isUser,
    required this.question,
    this.text = '',
    this.state = MessageState.waiting,
    this.error,
    this.networkError = false,
    this.serverId,
    this.conversationId,
    this.rating,
    this.details = const AnswerDetails(),
  });

  bool get isOver => state != MessageState.waiting && state != MessageState.writing;

  ChatMessage copyWith({
    String? text,
    MessageState? state,
    String? error,
    bool? networkError,
    int? serverId,
    String? conversationId,
    int? Function()? rating,
    AnswerDetails? details,
  }) =>
      ChatMessage(
        key: key,
        isUser: isUser,
        question: question,
        text: text ?? this.text,
        state: state ?? this.state,
        error: error ?? this.error,
        networkError: networkError ?? this.networkError,
        serverId: serverId ?? this.serverId,
        conversationId: conversationId ?? this.conversationId,
        rating: rating == null ? this.rating : rating(),
        details: details ?? this.details,
      );
}

class ChatSummary {
  final String id;
  final String title;
  final DateTime updatedAt;

  const ChatSummary({required this.id, required this.title, required this.updatedAt});
}

/// What arrives while an answer is being written.
sealed class AnswerEvent {
  const AnswerEvent();
}

class AnswerStarted extends AnswerEvent {
  final String conversationId;
  final AnswerDetails details;

  /// An earlier message whose proposed change has a new status.
  final int? updatedMessageId;
  final ActionStatus? updatedStatus;

  const AnswerStarted({
    required this.conversationId,
    required this.details,
    this.updatedMessageId,
    this.updatedStatus,
  });
}

class AnswerText extends AnswerEvent {
  final String text;
  const AnswerText(this.text);
}

class AnswerFinished extends AnswerEvent {
  final int? messageId;
  final List<int> cited;
  final List<String> suggestions;
  final List<String> notices;

  const AnswerFinished({
    this.messageId,
    this.cited = const [],
    this.suggestions = const [],
    this.notices = const [],
  });
}
