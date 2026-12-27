import 'package:dio/dio.dart' show CancelToken;

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_result.dart';
import '../../domain/entities/chat.dart';
import '../../domain/repositories/assistant_repository.dart';
import '../models/chat_json.dart';

class AssistantRepositoryImpl implements AssistantRepository {
  final ApiClient _api;

  const AssistantRepositoryImpl(this._api);

  @override
  Future<ApiResult<AssistantStatus>> status() => _api.get(
        path: ApiEndpoints.aiStatus,
        fromJson: (data) => ChatJson.status(data as Json),
      );

  @override
  Stream<AnswerEvent> ask(
    String message, {
    String? conversationId,
    int? cardId,
    bool useWallet = false,
    CancelToken? cancelToken,
  }) async* {
    final events = _api.postStream(
      path: ApiEndpoints.aiChatStream,
      data: {
        'message': message,
        'conversation_id': conversationId,
        'card_id': cardId,
        'use_wallet': useWallet,
      },
      cancelToken: cancelToken,
    );
    await for (final event in events) {
      switch (event.name) {
        case 'meta':
          yield ChatJson.started(event.data);
        case 'delta':
          yield AnswerText(event.data['text'] as String);
        case 'done':
          yield ChatJson.finished(event.data);
        case 'error':
          throw ApiFailure<void>(event.data['message'] as String);
      }
    }
  }

  @override
  Future<ApiResult<ChatAction>> decide(
    String conversationId,
    int messageId, {
    required bool confirm,
    List<ActionItem> items = const [],
  }) =>
      _api.post(
        path: ApiEndpoints.aiAction(conversationId, messageId),
        data: {
          'decision': confirm ? 'confirm' : 'cancel',
          'items': [
            for (final item in items)
              {
                'card_id': item.card!.id,
                'user_card_id': item.card!.userCardId,
                'fields': ChatJson.fieldsToJson(item.fields),
              },
          ],
        },
        fromJson: (data) => ChatJson.action((data as Json)['action'] as Json)!,
      );

  @override
  Future<ApiResult<bool>> rate(String conversationId, int messageId, int rating) => _api.post(
        path: ApiEndpoints.aiFeedback(conversationId, messageId),
        data: {'rating': rating},
        fromJson: (_) => true,
      );

  @override
  Future<ApiResult<List<ChatSummary>>> chats() => _api.get(
        path: ApiEndpoints.aiConversations,
        fromJson: (data) => [for (final j in data as List) ChatJson.summary(j as Json)],
      );

  @override
  Future<ApiResult<List<ChatMessage>>> chat(String id, {required int firstKey}) => _api.get(
        path: ApiEndpoints.aiConversation(id),
        fromJson: (data) => ChatJson.messages(data as Json, firstKey: firstKey),
      );

  @override
  Future<ApiResult<bool>> deleteChat(String id) => _api.delete(
        path: ApiEndpoints.aiConversation(id),
        fromJson: (_) => true,
      );
}
