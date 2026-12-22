import 'package:exam_night/core/l10n/strings.dart';
import 'package:teacher_app/teacher_providers.dart';
import 'package:teacher_app/features/dashboard/domain/honour_entry_row.dart';
import 'package:teacher_app/features/dashboard/domain/roster_student.dart';
import 'package:teacher_app/features/dashboard/domain/teacher_repository.dart';
import 'package:teacher_app/features/dashboard/domain/week_board_row.dart';
import 'package:teacher_app/features/dashboard/presentation/dashboard_controller.dart';
import 'package:teacher_app/features/dashboard/presentation/dashboard_screen.dart';
import 'package:teacher_app/features/dashboard/presentation/honour_tab.dart';
import 'package:teacher_app/features/dashboard/presentation/week_board_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTeacher implements TeacherRepository {
  bool approved = false;
  bool rejected = false;
  String? rejectedReason;
  String? consented;
  String? granted;

  @override
  Future<TeacherRoster> roster(String teacherKey) async =>
      const TeacherRoster(students: [], onlineCount: 0);

  @override
  Future<RosterStudent> addStudent({
    required String teacherKey,
    required String name,
    required int grade,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> resetPin({
    required String teacherKey,
    required String studentId,
  }) async {}

  @override
  Future<List<WeekBoardRow>> weekBoard(String teacherKey) async => const [];

  @override
  Future<List<HonourEntryRow>> honourEntries(String teacherKey) async =>
      const [];

  @override
  Future<void> recordConsent({
    required String teacherKey,
    required String entryId,
    required String reference,
  }) async {
    consented = reference;
  }

  @override
  Future<void> reviewHonourPhoto({
    required String teacherKey,
    required String entryId,
    required bool approve,
    String? reason,
  }) async {
    if (approve) {
      approved = true;
    } else {
      rejected = true;
      rejectedReason = reason;
    }
  }

  @override
  Future<void> grantHonour({
    required String teacherKey,
    required String studentId,
    required String achievement,
  }) async {
    granted = achievement;
  }
}

const _weekRow = WeekBoardRow(
  place: 1,
  studentId: 's1',
  displayName: 'نور',
  grade: 1,
  weekPoints: 15,
  daysPlayed: 2,
  correct: 2,
  answered: 3,
);

const _pendingEntry = HonourEntryRow(
  entryId: 'e1',
  studentId: 's1',
  displayName: 'نور',
  grade: 1,
  achievement: 'أتقن الحروف',
  photoStatus: 'pending',
  hasConsent: true,
);

Widget _wrap(Widget child, List<Override> overrides) => ProviderScope(
      overrides: overrides,
      child: MaterialApp(home: Scaffold(body: child)),
    );

void main() {
  test('a week board row reads the numbers the server sent', () {
    final row = WeekBoardRow.fromJson(const {
      'place': 2,
      'student_id': 's1',
      'display_name': 'نور',
      'grade': 1,
      'week_points': 25,
      'days_played': 3,
      'correct': 7,
      'answered': 9,
    });
    expect(row.place, 2);
    expect(row.weekPoints, 25);
    expect(row.daysPlayed, 3);
    expect(row.correct, 7);
    expect(row.answered, 9);
  });

  test('an honour entry keeps the consent and the photo decision apart', () {
    final withConsent = HonourEntryRow.fromJson(const {
      'entry_id': 'e1',
      'student_id': 's1',
      'display_name': 'نور',
      'grade': 1,
      'achievement': 'أتقن الحروف',
      'photo_status': 'pending',
      'consent_at': '2026-12-19T10:00:00Z',
    });
    expect(withConsent.hasConsent, isTrue);
    expect(withConsent.awaitingReview, isTrue);

    final withoutConsent = HonourEntryRow.fromJson(const {
      'entry_id': 'e2',
      'student_id': 's1',
      'display_name': 'نور',
      'grade': 1,
      'achievement': 'أتقن الحروف',
      'photo_status': 'none',
    });
    expect(withoutConsent.hasConsent, isFalse);
    expect(withoutConsent.awaitingReview, isFalse);
  });

  testWidgets('the week board shows points, days and the correct count',
      (tester) async {
    await tester.pumpWidget(_wrap(
      const WeekBoardTab(),
      [teacherWeekBoardProvider.overrideWith((ref) async => [_weekRow])],
    ));
    await tester.pumpAndSettle();

    expect(find.text('نور'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    expect(find.textContaining('2 ${Strings.dashboardDays}'), findsOneWidget);
  });

  testWidgets('a photo waiting for review can be approved', (tester) async {
    final teacher = _FakeTeacher();
    await tester.pumpWidget(_wrap(
      const HonourTab(),
      [
        teacherKeyProvider.overrideWith((ref) => 'key'),
        teacherRepositoryProvider.overrideWithValue(teacher),
        teacherHonourEntriesProvider
            .overrideWith((ref) async => [_pendingEntry]),
        teacherWeekBoardProvider.overrideWith((ref) async => [_weekRow]),
      ],
    ));
    await tester.pumpAndSettle();

    expect(find.text('نور'), findsWidgets);
    await tester.tap(find.text(Strings.dashboardApprove));
    await tester.pumpAndSettle();

    expect(teacher.approved, isTrue);
  });

  testWidgets('an entry with no consent asks for it before anything else',
      (tester) async {
    final teacher = _FakeTeacher();
    await tester.pumpWidget(_wrap(
      const HonourTab(),
      [
        teacherKeyProvider.overrideWith((ref) => 'key'),
        teacherRepositoryProvider.overrideWithValue(teacher),
        teacherHonourEntriesProvider.overrideWith(
          (ref) async => [
            const HonourEntryRow(
              entryId: 'e3',
              studentId: 's1',
              displayName: 'سيف',
              grade: 1,
              achievement: 'ساعد زميله',
              photoStatus: 'none',
              hasConsent: false,
            ),
          ],
        ),
        teacherWeekBoardProvider.overrideWith((ref) async => [_weekRow]),
      ],
    ));
    await tester.pumpAndSettle();

    expect(find.text(Strings.dashboardConsent), findsWidgets);
    expect(find.text(Strings.dashboardApprove), findsNothing);
  });

  test('رقم الدخول بيتحط على الطالب من غير ما يضيّع الرصيد ولا الاسم', () {
    const before = RosterStudent(
      studentId: 's1',
      displayName: 'نور',
      grade: 3,
      studentNumber: 41,
      balance: 450,
      pinSet: true,
    );
    final after = before.withLogin(loginNo: '418072', schoolType: 'government');
    expect(after.loginNo, '418072');
    expect(after.schoolType, 'government');
    expect(after.balance, 450);
    expect(after.displayName, 'نور');
    expect(before.loginNo, isNull);
  });

  testWidgets('صف الطالب في اللوحة بيعرض رقم الدخول ونوع المدرسة',
      (tester) async {
    await tester.pumpWidget(_wrap(
      RosterRow(
        student: const RosterStudent(
          studentId: 's1',
          displayName: 'نور',
          grade: 3,
          studentNumber: 41,
          balance: 450,
          pinSet: true,
          loginNo: '418072',
          schoolType: 'government',
        ),
        onResetPin: () {},
      ),
      const [],
    ));
    await tester.pumpAndSettle();

    expect(find.text('418072'), findsOneWidget);
    expect(find.textContaining(Strings.dashboardSchoolGovernment), findsOneWidget);
    expect(find.text('450'), findsOneWidget);
  });

  testWidgets('صف من غير رقم دخول بيقول إنه لسه ما اتولّدش', (tester) async {
    await tester.pumpWidget(_wrap(
      RosterRow(
        student: const RosterStudent(
          studentId: 's2',
          displayName: 'سيف',
          grade: 3,
          studentNumber: 42,
          balance: 0,
          pinSet: false,
        ),
        onResetPin: () {},
      ),
      const [],
    ));
    await tester.pumpAndSettle();

    expect(find.text(Strings.dashboardLoginMissing), findsOneWidget);
    expect(find.byIcon(Icons.copy), findsNothing);
  });
}
