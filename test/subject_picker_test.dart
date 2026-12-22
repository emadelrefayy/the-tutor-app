import 'dart:convert';
import 'dart:io';

import 'package:exam_night/core/di/providers.dart';
import 'package:exam_night/core/errors/app_failure.dart';
import 'package:exam_night/core/l10n/strings.dart';
import 'package:exam_night/core/storage/key_value_store.dart';
import 'package:exam_night/core/theme/app_theme.dart';
import 'package:exam_night/features/auth/domain/student_session.dart';
import 'package:exam_night/features/auth/presentation/auth_controller.dart';
import 'package:exam_night/features/characters/presentation/characters_controller.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/presentation/content_pack_controller.dart';
import 'package:exam_night/features/content/presentation/grade_screen.dart';
import 'package:exam_night/features/content/presentation/subject_picker_card.dart';
import 'package:exam_night/features/play/domain/play_request.dart';
import 'package:exam_night/features/play/presentation/play_controller.dart';
import 'package:exam_night/features/play/presentation/quick_round_button.dart';
import 'package:exam_night/features/school/data/school_type_store.dart';
import 'package:exam_night/features/school/domain/school_type.dart';
import 'helpers/fake_balance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ContentPack pack;
  late KeyValueStore store;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.open();
    await SchoolTypeStore(store).write(SchoolType.government);
    pack = ContentPack.fromJson(
      jsonDecode(File('assets/content/content_pack.json').readAsStringSync())
          as Map<String, dynamic>,
    );
  });

  List<Override> overrides(
          {required int grade, ContentPack? withPack, Object? packError}) =>
      [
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
        contentPackProvider.overrideWith((ref) async {
          if (packError != null) throw packError;
          return withPack ?? pack;
        }),
        charactersProvider.overrideWith((ref) async => pack.characters),
        // The picker asks the server whether a newer pack exists. A test says
        // no, rather than reaching for a network that is not there.
        contentRefreshProvider.overrideWith((ref) async => false),
      ];

  Widget wrap(Widget child,
      {required int grade,
      ContentPack? withPack,
      Object? packError,
      bool scroll = true}) {
    return ProviderScope(
      overrides:
          overrides(grade: grade, withPack: withPack, packError: packError),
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
        // A card goes inside a page; a screen brings its own Scaffold.
        home: scroll
            ? Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: child,
                ),
              )
            : child,
      ),
    );
  }

  test('a round holds only the subject the student picked', () async {
    final container = ProviderContainer(overrides: overrides(grade: 1));
    addTearDown(container.dispose);
    await container.read(contentPackProvider.future);

    final controller = container.read(playControllerProvider.notifier);
    controller.start(const PlayRequest(grade: 1, subjectId: 'math', term: 1));

    final round = container.read(playControllerProvider);
    expect(round, isNotNull);
    expect(round!.questions, isNotEmpty);
    expect(
      round.questions.every((question) => question.subjectId == 'math'),
      isTrue,
      reason: 'one subject per round, never a mix',
    );
    expect(round.questions.length, lessThanOrEqualTo(PlayController.roundSize));
    expect(PlayController.roundSize, 10, reason: 'ten, like the old game');
  });

  testWidgets('the picker starts a round in the subject that was tapped',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(const SubjectPickerCard(), grade: 1));
    await tester.pumpAndSettle();

    // Grade one studies four subjects, and the card names them.
    expect(find.text('عربي'), findsOneWidget);
    // الترم الأول والترم الثاني زرارين كبار فوق بعض، مش جنب بعض.
    expect(find.text(Strings.termOne), findsOneWidget);
    expect(find.text(Strings.termTwo), findsOneWidget);
    final termOneBox = tester.getRect(find.text(Strings.termOne));
    final termTwoBox = tester.getRect(find.text(Strings.termTwo));
    expect(termTwoBox.top, greaterThan(termOneBox.bottom),
        reason: 'الترم التاني تحت الأول، مش جنبه');
    expect((termTwoBox.center.dx - termOneBox.center.dx).abs(),
        lessThan(2), reason: 'الاتنين في نفس العمود');

    // زرار الترم الأول مفتوح أصلًا، فبنضغط زرار «العب» بتاع أول مادة.
    await tester.tap(find.text(Strings.offeringsStart).first);
    await tester.pumpAndSettle();

    // A round opened on its own screen, titled with the subject.
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('عربي'), findsOneWidget);
    // عدّاد السؤال نفسه، مش أي نص فيه كلمة «سؤال» (كلام الشخصية فيه «السؤال»).
    expect(find.textContaining('${Strings.playQuestionOf} 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a subject with no questions says so and cannot start a round',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // Grade four studies science, but this pack carries no science questions.
    final arabicOnly = ContentPack(
      version: pack.version,
      label: pack.label,
      schemaVersion: pack.schemaVersion,
      publishedAt: pack.publishedAt,
      subjects: pack.subjects,
      questions:
          pack.questions.where((q) => q.subjectId == 'arabic').toList(),
      characters: pack.characters,
    );

    await tester.pumpWidget(
      wrap(const SubjectPickerCard(), grade: 4, withPack: arabicOnly),
    );
    await tester.pumpAndSettle();

    expect(find.text('علوم'), findsOneWidget);
    expect(find.text(Strings.comingSoon), findsWidgets);

    // The empty subject has no button: tapping its label opens nothing.
    await tester.tap(find.text('علوم'));
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('term two opens its own subjects, not both terms at once',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(const SubjectPickerCard(), grade: 1));
    await tester.pumpAndSettle();

    // مواد الترم الأول ظاهرة، والترم التاني مش مختلط معاها.
    expect(find.text('عربي'), findsOneWidget);

    await tester.tap(find.text(Strings.termTwo));
    await tester.pumpAndSettle();

    // بعد اختيار الترم التاني، الشاشة بتعرض مواد الترم التاني بس: نفس المواد
    // بأسئلتها التانية، ومفيش زرارين ترمين جنب بعض.
    expect(find.text(Strings.termOne), findsOneWidget);
    expect(find.text(Strings.termTwo), findsOneWidget);
    expect(find.text('عربي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the grade screen marks the student grade and locks the rest',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(const GradeScreen(), grade: 4, scroll: false));
    await tester.pumpAndSettle();

    expect(find.text(Strings.gradeMine), findsOneWidget);
    expect(find.text(Strings.gradeName(4)), findsOneWidget);
    // The student's own grade shows what the phone really holds.
    expect(find.textContaining(Strings.gradeQuestions), findsOneWidget);

    // Another grade explains where the grade comes from instead of switching.
    await tester.tap(find.text(Strings.gradeName(6)));
    await tester.pumpAndSettle();
    expect(find.text(Strings.gradeLocked), findsOneWidget);
    expect(find.text(Strings.gradeMine), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a grade that changed on the server asks for a new sign-in',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(
      const SubjectPickerCard(),
      grade: 4,
      packError: const AppFailure(FailureCode.notAllowed),
    ));
    await tester.pumpAndSettle();

    // Not a raw exception, and not "wrong key": the fix is a new sign-in.
    expect(find.text(Strings.packGradeChanged), findsOneWidget);
    expect(find.text(Strings.packRetry), findsOneWidget);
    expect(find.textContaining('AppFailure'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a download that failed says so and offers a retry',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(
      const SubjectPickerCard(),
      grade: 4,
      packError: const AppFailure(FailureCode.network),
    ));
    await tester.pumpAndSettle();

    expect(find.text(Strings.packDownloadFailed), findsOneWidget);
    expect(find.text(Strings.packRetry), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the quick round button opens a round without choosing a subject',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(const QuickRoundButton(), grade: 1));
    await tester.pumpAndSettle();

    expect(find.text(Strings.playQuickRound), findsOneWidget);
    expect(find.text(Strings.playQuickRoundNote), findsOneWidget);

    await tester.tap(find.text(Strings.playQuickRound));
    await tester.pumpAndSettle();

    // A round opened on its own screen, with questions in it.
    expect(find.byType(AppBar), findsOneWidget);
    // العنوان بيفتح على السؤال الأول، فالعداد بيبقى «سؤال 1 من …».
    // بنقارن بالشكل الكامل مش كلمة «سؤال» لوحدها، لأن وصف الشخصية فيه
    // كلمة «السؤال» كمان، فالمطابقة العامة بتلاقي عنصرين.
    expect(
      find.textContaining('${Strings.playQuestionOf} 1 ${Strings.playOf}'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
