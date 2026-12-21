import 'dart:convert';
import 'dart:io';

import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/auth/presentation/auth_controller.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/features/school/data/school_type_store.dart';
import 'package:exam_night/features/school/domain/school_type.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/domain/written_safety.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/features/play/domain/attempt_outcome.dart';
import 'package:exam_night/features/play/domain/play_request.dart';
import 'package:exam_night/features/play/presentation/play_controller.dart';
import 'package:exam_night/features/play/presentation/play_view.dart';
import 'helpers/fake_balance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for the network. The server is the only thing that scores, so a
/// test says what it would have said.
class _FakeSubmitter implements AttemptSubmitter {
  _FakeSubmitter(this.outcome);

  final AttemptOutcome outcome;
  int calls = 0;
  int? lastChosenIndex;
  String? lastWrittenAnswer;

  @override
  Future<AttemptOutcome> submit({
    required String token,
    required String questionId,
    required int hintsUsed,
    int? chosenIndex,
    String? writtenAnswer,
  }) async {
    calls++;
    lastChosenIndex = chosenIndex;
    lastWrittenAnswer = writtenAnswer;
    return outcome;
  }
}

/// Starts a round the way the subject picker does, once the pack is on screen.
///
/// The round is no longer built by itself: a student has to pick a subject
/// first, so a test has to pick one too.
class _StartRound extends ConsumerWidget {
  const _StartRound({required this.request, required this.child});

  final PlayRequest request;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(schoolPackProvider).whenData((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ref.read(playControllerProvider) == null) {
          ref.read(playControllerProvider.notifier).start(request);
        }
      });
    });
    return child;
  }
}

void main() {
  late ContentPack pack;
  late KeyValueStore store;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.open();
    await SchoolTypeStore(store).write(SchoolType.government);
    // الشخصيات اتقدمت خلاص: التقديم بيظهر مرة واحدة للطالب، ومش هو اللي
    // بيتختبر هنا.
    await store.writeMap('character_intro_v1', {
      'seen': ['roma', 'mouka', 'salim', 'yahya'],
    });
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
  });

  Widget wrap({
    AttemptSubmitter? submitter,
    ContentPack? withPack,
    int grade = 1,
    required PlayRequest request,
  }) {
    return ProviderScope(
      overrides: [
        // The round reads the pack through the school type now, so the store it
        // lives in has to exist even in a test that never shows that screen.
        keyValueStoreProvider.overrideWithValue(store),
        // The round header shows the purse, which needs a balance with no
        // server behind it.
        balanceRepositoryProvider.overrideWithValue(FakeBalance()),
        currentSessionProvider.overrideWithValue(
          StudentSession(
            token: 't',
            studentId: 's',
            displayName: 'روما',
            grade: grade,
            signedInAt: DateTime.utc(2026, 12, 19),
          ),
        ),
        contentPackProvider.overrideWith((ref) async => withPack ?? pack),
        charactersProvider.overrideWith((ref) async => pack.characters),
        if (submitter != null)
          attemptSubmitterProvider.overrideWithValue(submitter),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, inner) =>
            Directionality(textDirection: TextDirection.rtl, child: inner!),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: _StartRound(request: request, child: const PlayView()),
          ),
        ),
      ),
    );
  }

  /// The first subject of a grade and term that really has something to play.
  String firstPlayableSubject(ContentPack source,
      {required int grade, int term = 1}) {
    return source.questions
        .firstWhere((q) => q.grade == grade && q.term == term)
        .subjectId;
  }

  testWidgets('the practice round asks, answers, and reacts', (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final submitter = _FakeSubmitter(const AttemptOutcome(
      saved: true,
      correct: false,
      points: 0,
      duplicate: false,
      capped: false,
    ));

    final subject = firstPlayableSubject(pack, grade: 1);
    await tester.pumpWidget(wrap(
      submitter: submitter,
      request: PlayRequest(grade: 1, subjectId: subject, term: 1),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining(Strings.playQuestionOf), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tap the last option: on the starter question that is a wrong answer.
    final options = find.byType(InkWell);
    // البدائل بقت أطول، فآخر بديل ممكن يبقى تحت حدود الشاشة في الاختبار:
    // بننزّل عليه الأول زي ما الطالب بيعمل.
    await tester.ensureVisible(options.last);
    await tester.pumpAndSettle();
    await tester.tap(options.last);
    await tester.pumpAndSettle();

    expect(find.textContaining(Strings.playWrong), findsOneWidget);
    expect(submitter.calls, 1, reason: 'the answer goes to the server');
    expect(find.textContaining('مافيش نقاط'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a written question is typed, and the server judges it',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // A pack of written questions only, from grade four: below that the round
    // never serves one, so the rule is not what this test is about.
    final written = pack.questions
        .where((q) =>
            q.grade == 4 &&
            q.kind == QuestionKind.written &&
            writtenAnswerIsSafe(q.acceptedAnswers))
        .toList();
    expect(written, isNotEmpty);
    // One subject, because a round is one subject now.
    final subject = written.first.subjectId;
    final writtenPack = ContentPack(
      version: pack.version,
      label: pack.label,
      schemaVersion: pack.schemaVersion,
      publishedAt: pack.publishedAt,
      subjects: pack.subjects,
      questions: written.where((q) => q.subjectId == subject).toList(),
      characters: pack.characters,
    );

    final submitter = _FakeSubmitter(const AttemptOutcome(
      saved: true,
      correct: true,
      points: 10,
      duplicate: false,
      capped: false,
    ));
    await tester.pumpWidget(wrap(
      submitter: submitter,
      withPack: writtenPack,
      grade: 4,
      request: PlayRequest(grade: 4, subjectId: subject, term: 1),
    ));
    await tester.pumpAndSettle();

    // A written question shows a box and a check button, not options.
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text(Strings.playCheck), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextField), '  إجابة الطالب  ');
    await tester.tap(find.text(Strings.playCheck));
    await tester.pumpAndSettle();

    expect(submitter.calls, 1, reason: 'the answer goes to the server');
    expect(submitter.lastWrittenAnswer, 'إجابة الطالب',
        reason: 'what was typed is what is sent');
    expect(submitter.lastChosenIndex, isNull,
        reason: 'a written answer picks no option');
    expect(find.textContaining('+10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('grade one is never asked to type, even with written questions',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // A pack that is nothing but written questions, served to a grade-one
    // student: the round must find nothing to show rather than a typing box.
    final writtenOnly = ContentPack(
      version: pack.version,
      label: pack.label,
      schemaVersion: pack.schemaVersion,
      publishedAt: pack.publishedAt,
      subjects: pack.subjects,
      questions: pack.questions
          .where((q) => q.grade == 1 && q.kind == QuestionKind.written)
          .toList(),
      characters: pack.characters,
    );

    await tester.pumpWidget(wrap(
      withPack: writtenOnly,
      grade: 1,
      request: const PlayRequest(grade: 1, subjectId: 'arabic', term: 1),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing,
        reason: 'a grade-one student is never asked to type');
    expect(find.text(Strings.playNoContentForGrade), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the round opens on a term with content, and can switch',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // Arabic in grade one has both terms, so the switch is offered.
    await tester.pumpWidget(wrap(
      request: const PlayRequest(grade: 1, subjectId: 'arabic', term: 1),
    ));
    await tester.pumpAndSettle();

    expect(find.text(Strings.playTermOne), findsOneWidget);
    expect(find.text(Strings.playTermTwo), findsOneWidget);
    final termOnePrompt = pack.questions
        .firstWhere((q) =>
            q.grade == 1 &&
            q.subjectId == 'arabic' &&
            q.term == 1 &&
            q.kind == QuestionKind.choice)
        .prompt;
    expect(find.text(termOnePrompt), findsOneWidget);

    await tester.tap(find.text(Strings.playTermTwo));
    await tester.pumpAndSettle();

    // The term-two bank is a different set of questions, and it is now on
    // screen instead of the term-one one.
    final termTwoPrompt = pack.questions
        .firstWhere((q) =>
            q.grade == 1 &&
            q.subjectId == 'arabic' &&
            q.term == 2 &&
            q.kind == QuestionKind.choice)
        .prompt;
    expect(find.text(termTwoPrompt), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
