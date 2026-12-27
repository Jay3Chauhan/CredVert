import 'dart:convert';

import 'package:credvert/core/network/api_client.dart';
import 'package:credvert/core/network/api_result.dart';
import 'package:credvert/core/storage/local_cache_service.dart';
import 'package:credvert/core/storage/secure_vault_service.dart';
import 'package:credvert/features/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Replies to every request with one JSON body.
class _FakeServer implements HttpClientAdapter {
  Object body;
  bool offline = false;
  final List<RequestOptions> requests = [];
  _FakeServer(this.body);

  @override
  Future<ResponseBody> fetch(RequestOptions options, _, _) async {
    requests.add(options);
    if (offline) throw DioException.connectionError(requestOptions: options, reason: 'Offline');
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'message': '', 'data': body}),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _card({int? dueDay}) => {
      'id': 42,
      'card_id': 7,
      'nickname': 'Travel',
      'last_4_digits': '1234',
      'statement_day': 15,
      'due_day': dueDay,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final vault = <String, String>{};

  setUp(() {
    vault.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
        final args = call.arguments as Map;
        final key = args['key'] as String?;
        switch (call.method) {
          case 'write':
            vault[key!] = args['value'] as String;
          case 'read':
            return vault[key];
          case 'delete':
            vault.remove(key);
        }
        return null;
      },
    );
  });

  Future<(WalletRepositoryImpl, _FakeServer, SecureVaultService)> setUpWallet(Object body) async {
    SharedPreferences.setMockInitialValues({'cs_auth_token': 'token'});
    final cache = LocalCacheService(await SharedPreferences.getInstance());
    final server = _FakeServer(body);
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))..httpClientAdapter = server;
    final secure = SecureVaultService();
    final api = ApiClient(cacheService: cache, dio: dio);
    return (WalletRepositoryImpl(apiClient: api, vaultService: secure, cacheService: cache), server, secure);
  }

  test('a signed-in offline wallet distinguishes saved cards from missing data', () async {
    final (wallet, server, _) = await setUpWallet([_card()]);
    server.offline = true;
    final failed = await wallet.getUserCards();
    expect(failed.isNetworkError, isTrue);
    expect(failed.dataOrNull, isNull);
    server.offline = false;
    expect((await wallet.getUserCards()).dataOrNull, hasLength(1));
    server.offline = true;
    final cached = await wallet.getUserCards();
    expect(cached.dataOrNull, hasLength(1));
    expect((cached as ApiSuccess).fromCache, isTrue);
  });

  test('a due day set elsewhere reaches a card already on the phone', () async {
    final (wallet, server, _) = await setUpWallet([_card()]);
    expect((await wallet.getUserCards()).dataOrNull!.single.dueDay, isNull);
    server.body = [_card(dueDay: 5)]; // Set by asking the assistant.
    expect((await wallet.getUserCards()).dataOrNull!.single.dueDay, 5);
  });

  test('days until payment count calendar days', () async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final (wallet, _, _) = await setUpWallet([_card(dueDay: tomorrow.day)]);
    expect((await wallet.getUserCards()).dataOrNull!.single.daysUntilDue, 1);
  });

  test('editing sends the due day', () async {
    final (wallet, server, _) = await setUpWallet([_card()]);
    final card = (await wallet.getUserCards()).dataOrNull!.single;
    server.body = _card(dueDay: 9);
    final result = await wallet.updateUserCard(card, dueDay: 9);
    expect((result as ApiSuccess).data.dueDay, 9);
    expect(server.requests.last.data, {'due_day': 9});
  });

  test('a card removed by chat leaves no number on the phone', () async {
    final (wallet, server, secure) = await setUpWallet([_card()]);
    await wallet.getUserCards();
    await secure.saveCardSecrets(userCardId: 42, cardNumber: '0000000000001234', cvv: '000', expiry: '01/30');
    expect(await secure.hasCardSecrets(42), isTrue);
    server.body = <dynamic>[];
    await wallet.forgetRemovedCard(42);
    expect(vault, isEmpty);
    expect((await wallet.getUserCards()).dataOrNull, isEmpty);
  });
}
