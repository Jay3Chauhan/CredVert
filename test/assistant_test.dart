import 'dart:async';
import 'dart:convert';

import 'package:credvert/core/constants/app_assets.dart';
import 'package:credvert/core/constants/app_dimensions.dart';
import 'package:credvert/core/network/api_result.dart';
import 'package:credvert/core/network/server_events.dart';
import 'package:credvert/core/storage/local_cache_service.dart';
import 'package:credvert/core/theme/app_theme.dart';
import 'package:credvert/core/utils/message_sanitizer.dart';
import 'package:credvert/core/widgets/app_illustration.dart';
import 'package:credvert/features/assistant/data/models/chat_json.dart';
import 'package:credvert/features/assistant/domain/entities/chat.dart';
import 'package:credvert/features/assistant/domain/repositories/assistant_repository.dart';
import 'package:credvert/features/assistant/presentation/providers/assistant_provider.dart';
import 'package:credvert/features/assistant/presentation/screens/assistant_screen.dart';
import 'package:credvert/features/auth/data/repositories/auth_repository.dart';
import 'package:credvert/features/auth/domain/entities/user.dart';
import 'package:credvert/features/auth/presentation/providers/auth_provider.dart';
import 'package:credvert/features/wallet/presentation/providers/wallet_provider.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'card_flow_test.dart' show FakeWalletRepository;

const _infinia = ActionCard(id: 145, name: 'HDFC Infinia Metal', bank: 'HDFC');

ChatAction _addAction({ActionStatus status = ActionStatus.proposed}) => ChatAction(
      type: ActionType.walletAdd,
      status: status,
      items: const [
        ActionItem(card: _infinia, fields: WalletFields(dueDay: 5)),
      ],
    );

AnswerStarted _started({ChatAction? action, AnswerDetails? details, int? updatedId, ActionStatus? updated}) =>
    AnswerStarted(
      conversationId: 'chat-1',
      details: details ?? AnswerDetails(action: action),
      updatedMessageId: updatedId,
      updatedStatus: updated,
    );

class FakeAssistantRepository implements AssistantRepository {
  /// One script per question, in order.
  final List<Stream<AnswerEvent> Function()> scripts;
  final List<({String message, String? chat, int? card, bool wallet})> asked = [];
  final List<({bool confirm, List<ActionItem> items})> decisions = [];
  ApiResult<ChatAction>? decision;

  FakeAssistantRepository([this.scripts = const []]);

  @override
  Future<ApiResult<AssistantStatus>> status() async => const ApiSuccess(
        AssistantStatus(enabled: true, maxMessageChars: 1000, suggestions: ['Compare two cards'], disclaimer: ''),
      );

  @override
  Stream<AnswerEvent> ask(
    String message, {
    String? conversationId,
    int? cardId,
    bool useWallet = false,
    CancelToken? cancelToken,
  }) {
    asked.add((message: message, chat: conversationId, card: cardId, wallet: useWallet));
    return scripts[asked.length - 1]();
  }

  @override
  Future<ApiResult<ChatAction>> decide(
    String conversationId,
    int messageId, {
    required bool confirm,
    List<ActionItem> items = const [],
  }) async {
    decisions.add((confirm: confirm, items: items));
    return decision ??
        ApiSuccess(
          _addAction(status: confirm ? ActionStatus.done : ActionStatus.cancelled).copyWith(items: items),
        );
  }

  @override
  Future<ApiResult<bool>> rate(String conversationId, int messageId, int rating) async =>
      const ApiFailure('offline');

  @override
  Future<ApiResult<List<ChatSummary>>> chats() async => const ApiSuccess([]);

  @override
  Future<ApiResult<List<ChatMessage>>> chat(String id, {required int firstKey}) async => ApiSuccess([
        ChatMessage(key: firstKey, isUser: true, question: 'q', text: 'q', state: MessageState.done),
      ]);

  @override
  Future<ApiResult<bool>> deleteChat(String id) async => const ApiSuccess(true);
}

class FakeAuthRepository implements AuthRepository {
  final User? user;
  FakeAuthRepository(this.user);

  @override
  User? restoreSession() => user;

  @override
  Future<ApiResult<User>> refreshProfile() async => ApiSuccess(user!);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Stream<AnswerEvent> _reply(String text, {ChatAction? action, int id = 7}) => Stream.fromIterable([
      _started(action: action),
      AnswerText(text),
      AnswerFinished(messageId: id),
    ]);

Future<AssistantProvider> _provider(FakeAssistantRepository repository, {bool noticeSeen = true}) async {
  SharedPreferences.setMockInitialValues({'cs_assistant_notice_v1': noticeSeen});
  final provider = AssistantProvider(repository, LocalCacheService(await SharedPreferences.getInstance()));
  await provider.loadStatus();
  return provider;
}

void main() {
  group('Message sanitizer', () {
    test('keeps only the last 4 digits and drops other secrets', () {
      final grouped = List.filled(4, '0000').join(' ').replaceRange(15, 19, '1234');
      final text = 'add infinia $grouped cvv 000 exp 01/30 due 5th';
      expect(MessageSanitizer.hasSecrets(text), isTrue);
      expect(MessageSanitizer.clean(text), 'add infinia ending 1234 due 5th');
    });

    test('leaves amounts and days alone', () {
      const text = 'I spend 5000 10000 15000 a month, due on the 5th, ending 1234';
      expect(MessageSanitizer.hasSecrets(text), isFalse);
      expect(MessageSanitizer.clean(text), text);
    });
  });

  test('events split across packets are read, keep-alives are skipped', () async {
    final bytes = utf8.encode(': keep-alive\n\nevent: delta\ndata: {"text":"₹500"}\n\nevent: done\ndata: {}\n\n');
    final packets = [for (final byte in bytes) [byte]];
    final events = await parseServerEvents(Stream.fromIterable(packets)).toList();
    expect(events.map((e) => e.name), ['delta', 'done']);
    expect(events.first.data['text'], '₹500');
  });

  test('server JSON becomes entities, and an unknown fee stays unknown', () {
    final started = ChatJson.started({
      'conversation_id': 'c',
      'cards': [
        {
          'id': 1,
          'slug': 's',
          'name': 'Card',
          'bank': 'Bank',
          'renewal_fee': null,
          'rate_percent': 3,
          'rate_up_to': 33,
          'rate_label': 'Base Rewards: 5 per ₹150',
        },
      ],
      'action': {'type': 'something_new', 'status': 'proposed', 'items': <dynamic>[]},
      'updated_action': {'message_id': 9, 'status': 'done'},
    });
    final card = started.details.cards.single;
    expect((card.renewalFee, card.ratePercent, card.rateUpTo, card.isBaseRate), (null, 3.0, 33.0, true));
    expect(started.details.action, isNull);
    expect((started.updatedMessageId, started.updatedStatus), (9, ActionStatus.done));
  });

  group('AssistantProvider', () {
    test('streams an answer and continues the same chat', () async {
      final repository = FakeAssistantRepository([() => _reply('Hello'), () => _reply('Again', id: 8)]);
      final provider = await _provider(repository);
      await provider.send('first');
      await provider.send('second');
      expect(provider.messages.map((m) => m.text), ['first', 'Hello', 'second', 'Again']);
      expect(provider.messages.last.state, MessageState.done);
      expect(repository.asked.map((a) => a.chat), [null, 'chat-1']);
    });

    test('an expired chat is asked again in a new one', () async {
      final repository = FakeAssistantRepository([
        () => _reply('Hello'),
        () => Stream.error(const ApiFailure<void>('gone', statusCode: 404)),
        () => _reply('Fresh'),
      ]);
      final provider = await _provider(repository);
      await provider.send('first');
      await provider.send('second');
      expect(provider.messages.last.text, 'Fresh');
      expect(repository.asked.map((a) => a.chat), [null, 'chat-1', null]);
    });

    test('failures show a message and can be retried in place', () async {
      final repository = FakeAssistantRepository([
        () => Stream.error(const ApiFailure<void>('You are asking very quickly.', statusCode: 429)),
        () => _reply('Better'),
      ]);
      final provider = await _provider(repository);
      await provider.send('q');
      expect(provider.messages.last.error, 'You are asking very quickly.');
      await provider.retry(provider.messages.last);
      expect(provider.messages.map((m) => m.text), ['q', 'Better']);
    });

    test('stop keeps the text, and a new chat ignores late words', () async {
      final events = StreamController<AnswerEvent>();
      final provider = await _provider(FakeAssistantRepository([() => events.stream]));
      final sending = provider.send('q');
      events
        ..add(_started())
        ..add(const AnswerText('Half an '));
      await pumpEventQueue();
      expect(provider.isAnswering, isTrue);
      provider.stop();
      events.add(const AnswerText('answer'));
      await events.close();
      await sending;
      expect((provider.messages.last.text, provider.messages.last.state), ('Half an ', MessageState.stopped));
      provider.newChat();
      expect(provider.messages, isEmpty);
      expect((provider.isAnswering, provider.conversationId), (false, null));
    });

    test('a confirmed card tells the wallet, and edits are sent', () async {
      final repository = FakeAssistantRepository([() => _reply('Add it?', action: _addAction())]);
      final provider = await _provider(repository);
      final removed = <List<int>>[];
      provider.onWalletChanged = removed.add;
      await provider.send('add infinia due 5th');
      provider.editItem(provider.messages.last, 0, fields: const WalletFields(dueDay: 9));
      expect(removed, isEmpty);
      expect(await provider.decide(provider.messages.last, confirm: true), isNull);
      expect(repository.decisions.single.items.single.fields.dueDay, 9);
      expect(provider.messages.last.details.action!.status, ActionStatus.done);
      expect(removed, [isEmpty]);
    });

    test('a removal passes on which card to erase from the vault', () async {
      const remove = ChatAction(
        type: ActionType.walletRemove,
        status: ActionStatus.proposed,
        items: [ActionItem(card: ActionCard(id: 1, name: 'A', bank: 'B', userCardId: 42))],
      );
      final repository = FakeAssistantRepository([
        () => _reply('Remove it?', action: remove),
        () => Stream.fromIterable([
              _started(updatedId: 7, updated: ActionStatus.done),
              const AnswerText('Done.'),
              const AnswerFinished(messageId: 8),
            ]),
      ]);
      final provider = await _provider(repository);
      final removed = <List<int>>[];
      provider.onWalletChanged = removed.add;
      await provider.send('remove it');
      await provider.send('yes'); // Confirmed by typing, not with the button.
      expect(removed, [
        [42],
      ]);
      expect(provider.messages[1].details.action!.status, ActionStatus.done);
    });

    test('a failed confirm keeps the form open', () async {
      final repository = FakeAssistantRepository([() => _reply('Add it?', action: _addAction())])
        ..decision = const ApiFailure('You already have this card');
      final provider = await _provider(repository);
      await provider.send('add');
      expect(await provider.decide(provider.messages.last, confirm: true), 'You already have this card');
      expect(provider.messages.last.details.action!.isOpen, isTrue);
      expect(provider.isSaving(provider.messages.last), isFalse);
    });

    test('incomplete digits cannot be confirmed', () {
      final action = _addAction();
      expect(action.isReady, isTrue);
      final partial = action.copyWith(
        items: [action.items.first.copyWith(fields: const WalletFields(last4Digits: '12'))],
      );
      expect(partial.isReady, isFalse);
    });

    test('a guest continues after signing in, and sign-out clears everything', () async {
      final repository = FakeAssistantRepository([
        () => _reply('Sign in', action: _addAction(status: ActionStatus.needsSignIn)),
        () => _reply('Add it?', action: _addAction()),
      ]);
      final provider = await _provider(repository);
      await provider.send('add infinia');
      expect(provider.isWaitingForSignIn, isTrue);
      await provider.onSignedIn();
      expect(provider.messages.length, 2);
      expect(provider.messages.last.details.action!.status, ActionStatus.proposed);
      provider.reset();
      expect(provider.messages, isEmpty);
    });

    test('wallet names are shared only with permission', () async {
      final repository = FakeAssistantRepository([for (var i = 0; i < 3; i++) () => _reply('A')]);
      final provider = await _provider(repository);
      await provider.send('which of my cards');
      await provider.answerWithAi(provider.messages.last, always: false);
      await provider.answerWithAi(provider.messages.last, always: true);
      expect(repository.asked.map((a) => a.wallet), [false, true, true]);
      expect(provider.sharesWallet, isTrue);
    });

    test('a rating that fails to save is undone', () async {
      final provider = await _provider(FakeAssistantRepository([() => _reply('A')]));
      await provider.send('q');
      await provider.rate(provider.messages.last, 1);
      expect(provider.messages.last.rating, isNull);
    });
  });

  group('AssistantScreen', () {
    Future<void> show(
      WidgetTester tester,
      AssistantProvider provider, {
      ThemeData? theme,
      double textScale = 1,
      Size size = const Size(360, 740),
    }) async {
      tester.view
        ..physicalSize = size * 2
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider),
            ChangeNotifierProvider(create: (_) => WalletProvider(FakeWalletRepository([]))),
            ChangeNotifierProvider(
              create: (_) => AuthProvider(
                FakeAuthRepository(const User(id: 1, email: 'a@example.com', fullName: 'Asha')),
              )..restore(),
            ),
          ],
          child: MaterialApp(
            theme: theme ?? AppTheme.darkTheme,
            home: MediaQuery.withClampedTextScaling(
              minScaleFactor: textScale,
              maxScaleFactor: textScale,
              child: const AssistantScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
    }

    Finder art(String asset) =>
        find.byWidgetPredicate((widget) => widget is AppIllustration && widget.asset == asset);

    testWidgets('a short screen keeps chat history scrollable at large text sizes', (tester) async {
      final provider = await _provider(FakeAssistantRepository());
      await show(tester, provider, theme: AppTheme.lightTheme, textScale: 1.3, size: const Size(320, 520));
      expect(art(AppAssets.assistantWelcome), findsOneWidget);
      await tester.tap(find.byTooltip('Your chats'));
      await tester.pumpAndSettle();
      expect(art(AppAssets.assistantHistory), findsOneWidget);
      await tester.ensureVisible(find.text('No chats yet'));
      await tester.pumpAndSettle();
      expect(find.text('AI may see my card names'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('waiting animation changes with sources and stops on first text', (tester) async {
      final events = StreamController<AnswerEvent>();
      final provider = await _provider(FakeAssistantRepository([() => events.stream]));
      await show(tester, provider, textScale: 1.3, size: const Size(320, 560));
      final reply = provider.send('Compare two cards');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final search = art(AppAssets.assistantSearching);
      expect(tester.getSize(search).height, AppDimensions.avatarSm);
      expect(tester.widget<LottieBuilder>(find.byType(LottieBuilder)).repeat, isTrue);

      events.add(_started(details: const AnswerDetails(sources: [ChatSource(number: 1, title: 'Card')])));
      await tester.pump();
      expect(search, findsNothing);
      expect(art(AppAssets.assistantWriting), findsOneWidget);
      events.add(const AnswerText('Here are the cards.'));
      await tester.pump();
      expect(find.byType(AppIllustration), findsNothing);
      events.add(const AnswerFinished(messageId: 2));
      await events.close();
      await reply;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduced motion keeps the waiting illustration still until failure', (tester) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final events = StreamController<AnswerEvent>();
      final provider = await _provider(FakeAssistantRepository([() => events.stream]));
      await show(tester, provider);
      final reply = provider.send('Which card?');
      await tester.pumpAndSettle();
      expect(tester.widget<LottieBuilder>(find.byType(LottieBuilder)).repeat, isFalse);
      expect(tester.widget<RawLottie>(find.byType(RawLottie)).progress, 1);
      events.addError(const ApiFailure<void>('Offline', isNetworkError: true));
      await events.close();
      await reply;
      await tester.pumpAndSettle();
      expect(art(AppAssets.assistantSearching), findsNothing);
      expect(art(AppAssets.offlineMark), findsOneWidget);
      expect(tester.widget<RawLottie>(find.byType(RawLottie)).progress, 1);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('an interrupted answer shows an alert until a retry succeeds', (tester) async {
      final provider = await _provider(FakeAssistantRepository([
        () => Stream.error(const ApiFailure<void>('The answer ended early. Please try again.')),
        () => _reply('Here is the result.'),
      ]));
      await show(tester, provider, theme: AppTheme.lightTheme, size: const Size(320, 640), textScale: 1.3);
      await provider.send('Which card?');
      await tester.pumpAndSettle();
      expect(art(AppAssets.alert), findsOneWidget);
      expect(art(AppAssets.offlineMark), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(art(AppAssets.alert), findsNothing);
      expect(provider.messages.last.state, MessageState.done);
    });

    testWidgets('the first question explains where it goes', (tester) async {
      final repository = FakeAssistantRepository([() => _reply('Hello **there**')]);
      final provider = await _provider(repository, noticeSeen: false);
      await show(tester, provider);
      await tester.tap(find.text('Compare two cards'));
      await tester.pumpAndSettle();
      expect(repository.asked, isEmpty);
      await tester.tap(find.text('I understand'));
      await tester.pumpAndSettle();
      expect(repository.asked.single.message, 'Compare two cards');
      expect(provider.noticeSeen, isTrue);
    });

    testWidgets('a card is added from the form', (tester) async {
      final repository = FakeAssistantRepository([() => _reply('Add **HDFC Infinia Metal**?', action: _addAction())]);
      final provider = await _provider(repository);
      await show(tester, provider);
      await tester.enterText(find.byType(TextField), 'add infinia due 5th');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Add to your wallet'), findsOneWidget);
      expect(find.text('5th'), findsOneWidget);

      await tester.tap(find.text('5th'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('12'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add card'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add card'));
      await tester.pumpAndSettle();
      expect(repository.decisions.single.items.single.fields.dueDay, 12);
      expect(find.text('Added to your wallet'), findsOneWidget);
      expect(art(AppAssets.assistantConfirmed), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await show(tester, provider);
      expect(find.text('Added to your wallet'), findsOneWidget);
      expect(art(AppAssets.assistantConfirmed), findsNothing);
    });

    testWidgets('fits small phones with large text, in both themes', (tester) async {
      const details = AnswerDetails(
        cards: [
          ChatCard(
            id: 1,
            slug: 'a',
            name: 'South Indian One Card with a very long name (Rupay)',
            bank: 'South Indian Bank',
            ratePercent: 1.5,
            rateUpTo: 33,
            estimatedReward: 14400,
          ),
        ],
        sources: [ChatSource(number: 1, title: 'A rather long source title that has to be cut', url: 'https://x.y')],
        wallet: [DueCard(userCardId: 1, card: _infinia, dueDay: 5, daysUntilDue: 2)],
        needsWallet: true,
      );
      for (final theme in [AppTheme.darkTheme, AppTheme.lightTheme]) {
        final repository = FakeAssistantRepository([
          () => Stream.fromIterable([
                _started(details: details),
                const AnswerText('Pick **this** [1].\n\n| Card | Fee | Cap |\n| --- | --- | --- |\n| A | ₹1 | ₹2 |\n'),
                const AnswerFinished(messageId: 3, cited: [1], suggestions: ['Which has better lounge access?'], notices: ['One line was left out.']),
              ]),
          () => _reply('Which one?', action: const ChatAction(type: ActionType.walletAdd, status: ActionStatus.needsCard, items: [ActionItem(options: [_infinia, _infinia])])),
        ]);
        final provider = await _provider(repository);
        await show(tester, provider, theme: theme, textScale: 1.3, size: const Size(320, 600));
        await provider.send('a question that is long enough to wrap onto more than one line');
        await tester.pumpAndSettle();
        await provider.send('add');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
