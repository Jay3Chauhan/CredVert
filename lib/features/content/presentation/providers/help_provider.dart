import 'package:flutter/foundation.dart';

import '../../../../core/utils/view_state.dart';
import '../../data/content_repository.dart';
import '../../domain/content_models.dart';

class HelpProvider extends ChangeNotifier {
  final ContentRepository _repository;
  bool _disposed = false;

  HelpProvider(this._repository);

  ViewState state = ViewState.initial;
  List<FaqItem> items = const [];
  String? error;
  bool networkError = false;

  Future<void> load() async {
    if (state.isLoading || state.isRefreshing) return;
    state = items.isEmpty ? ViewState.loading : ViewState.refreshing;
    notifyListeners();
    final result = await _repository.faq();
    if (_disposed) return;
    error = result.errorOrNull;
    networkError = result.isNetworkError;
    items = result.dataOrNull ?? items;
    state = result.isFailure
        ? ViewState.error
        : items.isEmpty
        ? ViewState.empty
        : ViewState.loaded;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
