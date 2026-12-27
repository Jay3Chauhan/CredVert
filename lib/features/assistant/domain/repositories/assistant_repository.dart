import 'package:dio/dio.dart' show CancelToken;

import '../../../../core/network/api_result.dart';
import '../entities/chat.dart';

abstract class AssistantRepository {
  Future<ApiResult<AssistantStatus>> status();

  /// Streams one answer. Throws [ApiFailure] with a readable message.
  Stream<AnswerEvent> ask(
    String message, {
    String? conversationId,
    int? cardId,
    bool useWallet = false,
    CancelToken? cancelToken,
  });

  /// Confirms or cancels a proposed change. Returns its final state.
  Future<ApiResult<ChatAction>> decide(
    String conversationId,
    int messageId, {
    required bool confirm,
    List<ActionItem> items = const [],
  });

  Future<ApiResult<bool>> rate(String conversationId, int messageId, int rating);

  Future<ApiResult<List<ChatSummary>>> chats();

  /// Messages of one chat, oldest first. [firstKey] numbers them on this phone.
  Future<ApiResult<List<ChatMessage>>> chat(String id, {required int firstKey});

  Future<ApiResult<bool>> deleteChat(String id);
}
