import 'package:flutter/foundation.dart';

import '../../../../core/network/api_result.dart';
import '../../../../core/utils/view_state.dart';
import '../../../catalog/domain/entities/catalog_card.dart';
import '../../data/content_repository.dart';

/// Catalog cards the user might apply for. Not the wallet.
class ShortlistProvider extends ChangeNotifier {
  final ContentRepository _repository;

  ShortlistProvider(this._repository);

  List<CatalogCard> cards = const [];
  ViewState state = ViewState.initial;
  bool networkError = false;
  int _revision = 0;
  String? error;

  @override
  void dispose() {
    ++_revision;
    super.dispose();
  }

  bool isSaved(int cardId) => cards.any((c) => c.id == cardId);

  Future<void> refresh() async {
    final revision = ++_revision;
    state = cards.isEmpty ? ViewState.loading : ViewState.refreshing;
    error = null;
    notifyListeners();
    final result = await _repository.savedCards();
    if (revision != _revision) return;
    networkError = result.isNetworkError;
    if (result case ApiSuccess(:final data)) {
      cards = data;
      state = cards.isEmpty ? ViewState.empty : ViewState.loaded;
    } else {
      state = ViewState.error;
      error = result.errorOrNull;
    }
    notifyListeners();
  }

  void clear() {
    ++_revision;
    state = ViewState.initial;
    networkError = false;
    cards = const [];
    error = null;
    notifyListeners();
  }

  /// Returns false when the request failed.
  Future<bool> toggle(int cardId) async {
    final revision = _revision;
    final saved = isSaved(cardId);
    final result = saved ? await _repository.unsaveCard(cardId) : await _repository.saveCard(cardId);
    if (!result.isSuccess) return false;
    if (revision != _revision) return true;
    if (saved) {
      ++_revision;
      cards = cards.where((c) => c.id != cardId).toList();
      error = null;
      networkError = false;
      state = cards.isEmpty ? ViewState.empty : ViewState.loaded;
      notifyListeners();
    } else {
      await refresh();
    }
    return true;
  }
}
