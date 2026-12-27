import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart';

import '../../../../core/network/api_result.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/message_sanitizer.dart';
import '../../../../core/utils/view_state.dart';
import '../../domain/entities/chat.dart';
import '../../domain/repositories/assistant_repository.dart';

/// The assistant's one open chat, the chat history, and proposed changes.
class AssistantProvider extends ChangeNotifier {
  final AssistantRepository _repository;
  final LocalCacheService _cache;

  AssistantProvider(this._repository, this._cache);

  /// Called after a confirmed change, so other screens show it at once.
  /// Carries the wallet ids of removed cards, whose stored numbers must go.
  void Function(List<int> removedIds)? onWalletChanged;
  VoidCallback? onShortlistChanged;

  AssistantStatus? _status;
  AssistantStatus? get status => _status;
  bool get isAvailable => _status?.enabled ?? false;

  final List<ChatMessage> _messages = [];
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  CancelToken? _cancel;
  bool get isAnswering => _cancel != null;

  ChatFocus? _focus;
  ChatFocus? get focus => _focus;

  /// The message whose change is being saved right now.
  int? _savingKey;
  bool isSaving(ChatMessage message) => _savingKey == message.key;

  int _historyRevision = 0;
  bool _historyRefreshFailed = false;
  bool get historyRefreshFailed => _historyRefreshFailed;
  bool _historyNetworkError = false;
  bool get historyNetworkError => _historyNetworkError;

  ViewState _historyState = ViewState.initial;
  ViewState get historyState => _historyState;
  List<ChatSummary> _history = const [];
  List<ChatSummary> get history => _history;

  String? _conversationId;
  String? get conversationId => _conversationId;
  int _nextKey = 0;

  bool get noticeSeen => _cache.assistantNoticeSeen;
  bool get sharesWallet => _cache.assistantSharesWallet;

  Future<void> acceptNotice() => _cache.setAssistantNoticeSeen();

  Future<void> setSharesWallet(bool value) async {
    await _cache.setAssistantSharesWallet(value);
    notifyListeners();
  }

  /// Starter questions depend on the wallet, so this runs again when it changes.
  Future<void> loadStatus() async {
    final result = await _repository.status();
    if (result case ApiSuccess(:final data)) {
      _status = data;
      notifyListeners();
    }
  }

  // --- Asking -----------------------------------------------------------------

  Future<void> send(String text) {
    final question = MessageSanitizer.clean(text);
    if (question.isEmpty || isAnswering) return Future.value();
    _messages.add(
      ChatMessage(key: _nextKey++, isUser: true, question: question, text: question, state: MessageState.done),
    );
    return _answer(question);
  }

  Future<void> retry(ChatMessage message) => _answer(message.question, replacing: message);

  /// Asks again with AI, which sees only the names of the wallet cards.
  Future<void> answerWithAi(ChatMessage message, {required bool always}) async {
    if (always) await setSharesWallet(true);
    await _answer(message.question, replacing: message, useWallet: true);
  }

  Future<void> _answer(String question, {ChatMessage? replacing, bool useWallet = false}) async {
    if (isAnswering) return;
    final cancel = _cancel = CancelToken();
    final reply = ChatMessage(key: _nextKey++, isUser: false, question: question);
    final index = replacing == null ? -1 : _messages.indexWhere((m) => m.key == replacing.key);
    index < 0 ? _messages.add(reply) : _messages[index] = reply;
    notifyListeners();

    try {
      try {
        await _run(reply.key, question, cancel, useWallet: useWallet);
      } on ApiFailure<void> catch (e) {
        // An expired chat should not block the question. Ask it in a new one.
        if (e.statusCode != 404 || _conversationId == null || _cancel != cancel) rethrow;
        _conversationId = null;
        await _run(reply.key, question, cancel, useWallet: useWallet);
      }
      if (cancel.isCancelled) {
        _update(reply.key, (m) => m.isOver ? m : m.copyWith(state: MessageState.stopped));
      } else if (_messages.any((m) => m.key == reply.key && !m.isOver)) {
        throw const ApiFailure<void>('The answer ended early. Please try again.');
      }
    } on ApiFailure<void> catch (e) {
      _update(
        reply.key,
        (m) => m.copyWith(state: MessageState.failed, error: e.message, networkError: e.isNetworkError),
      );
    } finally {
      if (_cancel == cancel) _cancel = null;
      notifyListeners();
    }
  }

  Future<void> _run(int key, String question, CancelToken cancel, {required bool useWallet}) async {
    String? newId;
    final events = _repository.ask(
      question,
      conversationId: _conversationId,
      cardId: _focus?.cardId,
      useWallet: useWallet || sharesWallet,
      cancelToken: cancel,
    );
    await for (final event in events) {
      if (cancel.isCancelled) return;
      switch (event) {
        case AnswerStarted():
          newId = event.conversationId;
          _update(key, (m) => m.copyWith(conversationId: newId, details: event.details));
          final status = event.updatedStatus;
          if (status != null) _setActionStatus(event.updatedMessageId!, status);
        case AnswerText():
          // The server saves a chat once it has text, so the id is not usable before this.
          if (_cancel == cancel) _conversationId = newId;
          _update(key, (m) => m.copyWith(text: m.text + event.text, state: MessageState.writing));
        case AnswerFinished():
          _update(
            key,
            (m) => m.copyWith(
              state: MessageState.done,
              serverId: event.messageId,
              details: m.details.copyWith(
                cited: event.cited,
                suggestions: event.suggestions,
                notices: event.notices,
              ),
            ),
          );
      }
    }
  }

  void _update(int key, ChatMessage Function(ChatMessage message) change) {
    final index = _messages.indexWhere((m) => m.key == key);
    if (index < 0) return; // A new chat was started meanwhile.
    _messages[index] = change(_messages[index]);
    notifyListeners();
  }

  /// Keeps the text shown so far. The server saves it as well.
  void stop() => _cancel?.cancel();

  void askAbout(ChatFocus focus) {
    _focus = focus;
    notifyListeners();
  }

  void clearFocus() {
    _focus = null;
    notifyListeners();
  }

  // --- Proposed changes -------------------------------------------------------

  void _setActionStatus(int serverId, ActionStatus status) {
    final index = _messages.indexWhere((m) => m.serverId == serverId && !m.isUser);
    final action = index < 0 ? null : _messages[index].details.action;
    if (action != null) _setAction(_messages[index].key, action.copyWith(status: status));
    if (status == ActionStatus.done) _announce(action);
  }

  void _setAction(int key, ChatAction action) =>
      _update(key, (m) => m.copyWith(details: m.details.copyWith(action: action)));

  void _announce(ChatAction? action) {
    if (action == null || action.type.isWallet) {
      onWalletChanged?.call([
        if (action?.type == ActionType.walletRemove)
          for (final item in action!.items) ?item.card?.userCardId,
      ]);
      unawaited(loadStatus());
    }
    if (action == null || !action.type.isWallet) onShortlistChanged?.call();
  }

  /// The user picked a card, or edited its details.
  void editItem(ChatMessage message, int index, {ActionCard? card, WalletFields? fields}) {
    final action = message.details.action!;
    final items = [...action.items];
    items[index] = items[index].copyWith(card: card, fields: fields);
    _setAction(message.key, action.copyWith(items: items));
  }

  /// Confirms or cancels. Returns an error to show, or null when it worked.
  Future<String?> decide(ChatMessage message, {required bool confirm}) async {
    final action = message.details.action;
    if (action == null || message.serverId == null || _savingKey != null) return null;
    _savingKey = message.key;
    notifyListeners();
    final result = await _repository.decide(
      message.conversationId!,
      message.serverId!,
      confirm: confirm,
      items: confirm ? action.items : const [],
    );
    _savingKey = null;
    return result.when(
      success: (updated) {
        _setAction(message.key, updated);
        if (updated.status == ActionStatus.done) _announce(updated);
        return null;
      },
      failure: (error, _) {
        notifyListeners();
        return error;
      },
    );
  }

  Future<void> rate(ChatMessage message, int rating) async {
    final before = message.rating;
    _update(message.key, (m) => m.copyWith(rating: () => rating));
    final result = await _repository.rate(message.conversationId!, message.serverId!, rating);
    if (!result.isSuccess) _update(message.key, (m) => m.copyWith(rating: () => before));
  }

  // --- Chats ------------------------------------------------------------------

  Future<void> loadHistory() async {
    final revision = ++_historyRevision;
    _historyRefreshFailed = false;
    _historyState = _history.isEmpty ? ViewState.loading : ViewState.refreshing;
    notifyListeners();
    final result = await _repository.chats();
    if (revision != _historyRevision) return;
    _historyRefreshFailed = result.isFailure && _history.isNotEmpty;
    _historyNetworkError = result.isNetworkError;
    result.when(
      success: (chats) {
        _history = chats;
        _historyState = chats.isEmpty ? ViewState.empty : ViewState.loaded;
      },
      failure: (_, _) => _historyState = _history.isEmpty ? ViewState.error : ViewState.loaded,
    );
    notifyListeners();
  }

  /// Returns an error to show, or null when the chat opened.
  Future<String?> openChat(String id) async {
    final result = await _repository.chat(id, firstKey: _nextKey);
    return result.when(
      success: (messages) {
        newChat();
        _messages.addAll(messages);
        _nextKey += messages.length;
        _conversationId = id;
        notifyListeners();
        return null;
      },
      failure: (error, _) => error,
    );
  }

  Future<String?> deleteChat(String id) async {
    final result = await _repository.deleteChat(id);
    if (!result.isSuccess) return result.errorOrNull;
    _history = _history.where((c) => c.id != id).toList();
    if (_history.isEmpty) _historyState = ViewState.empty;
    if (_conversationId == id) newChat();
    notifyListeners();
    return null;
  }

  void newChat() {
    _cancel?.cancel();
    _cancel = null;
    _messages.clear();
    _conversationId = null;
    _focus = null;
    notifyListeners();
  }

  // --- Session ----------------------------------------------------------------

  /// A guest asked for a change that needs an account.
  bool get isWaitingForSignIn => _messages.lastOrNull?.details.action?.status == ActionStatus.needsSignIn;

  /// Continues a request that was waiting for a sign-in.
  Future<void> onSignedIn() async {
    final waiting = isWaitingForSignIn ? _messages.last : null;
    await loadStatus();
    if (waiting != null) await retry(waiting);
  }

  /// Call on sign-out. Nothing of one account may be left for the next.
  void reset() {
    ++_historyRevision;
    _historyRefreshFailed = false;
    _historyNetworkError = false;
    _history = const [];
    _historyState = ViewState.initial;
    newChat();
    unawaited(loadStatus());
  }
}
