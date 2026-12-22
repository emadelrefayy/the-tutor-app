import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:exam_night/core/config/app_config.dart';
import 'package:exam_night/core/errors/app_failure.dart';
import 'package:exam_night/core/storage/file_store.dart';
import 'package:exam_night/features/content/data/content_pack_local_store.dart';
import 'package:exam_night/features/content/data/content_pack_repository_impl.dart';
import 'package:exam_night/features/content/domain/content_pack.dart';
import 'package:exam_night/features/content/domain/content_pack_repository.dart';

/// بنك اصطناعي بحجم البنك الحقيقي (٨٨٧٤ سؤال في ٩ دفعات).
List<Map<String, dynamic>> _questions(int count) => [
      for (var i = 0; i < count; i++)
        {
          'id': 'q-$i',
          'subject_id': 's-${i % 8}',
          'grade': 5,
          'term': 2,
          'unit': '1',
          'lesson': '1',
          'difficulty': 1,
          'prompt': 'سؤال $i',
          'options': ['أ', 'ب', 'ج', 'د'],
          'correct_index': i % 4,
          'kind': 'choice',
          'accepted_answers': <String>[],
          'lang': 'ar',
          'explanation': 'شرح $i',
        },
    ];

Map<String, dynamic> _packJson(int version, List<Map<String, dynamic>> qs) => {
      'version': version,
      'label': 'بنك تجربة',
      'schema_version': AppConfig.contentSchemaVersion,
      'published_at': '2026-12-22T00:00:00Z',
      'grade': 5,
      'subjects': [
        {'id': 's-0', 'name': 'رياضيات', 'character_id': 'c-0'},
      ],
      'characters': [
        {
          'id': 'c-0',
          'name': 'مستر',
          'subject': 'رياضيات',
          'personality': 'ودود',
          'art': <String, dynamic>{'idle': 'art/c0.png'},
          'animations': <String, dynamic>{},
        },
      ],
      'questions': qs,
    };

class _FakeRemote implements ContentPackRemote {
  _FakeRemote(this.all, {Map<int, int>? failPages, this.missingPaged = false})
      : failPages = failPages ?? <int, int>{};

  final List<Map<String, dynamic>> all;

  /// رقم الدفعة → كام مرة ترفض قبل ما تنجح (١ = أول دفعة).
  final Map<int, int> failPages;
  final bool missingPaged;

  int versionCalls = 0;
  int fetchCalls = 0;
  final List<int> offsets = [];
  int attempts = 0;

  @override
  Future<int> version() async {
    versionCalls++;
    return 999;
  }

  @override
  Future<ContentPack?> fetch(String token, int grade) async {
    fetchCalls++;
    return ContentPack.fromJson(_packJson(9, all));
  }

  @override
  Future<ContentPackPage?> fetchPage(
    String token,
    int grade, {
    required int offset,
    int limit = 1000,
  }) async {
    if (missingPaged) {
      throw const AppFailure(FailureCode.server,
          detail: 'Could not find the function public.content_pack_page');
    }
    offsets.add(offset);
    attempts++;
    final pageNumber = offset ~/ limit + 1;
    final remaining = failPages[pageNumber] ?? 0;
    if (remaining > 0) {
      failPages[pageNumber] = remaining - 1;
      throw const AppFailure(FailureCode.network);
    }
    final slice = all.skip(offset).take(limit).toList();
    return ContentPackPage(
      pack: ContentPack.fromJson(_packJson(9, slice)),
      total: all.length,
      offset: offset,
      limit: limit,
      hasMore: offset + slice.length < all.length,
    );
  }
}

class _FakeLocal extends ContentPackLocalStore {
  _FakeLocal() : super(FileStore());

  ContentPack? stored;
  ContentPack? partial;

  @override
  Future<ContentPack?> read() async => stored;

  @override
  Future<void> write(ContentPack pack) async => stored = pack;

  @override
  Future<ContentPack?> readPartial() async => partial;

  @override
  Future<void> writePartial(ContentPack pack) async => partial = pack;

  @override
  Future<void> clearPartial() async => partial = null;
}

class _FakeBundled extends ContentPackAssetDataSource {
  _FakeBundled(this.starter);

  final ContentPack starter;

  @override
  Future<ContentPack> load() async => starter;
}

void main() {
  final all = _questions(8874);

  ContentPackRepositoryImpl repo(_FakeRemote remote, _FakeLocal local) =>
      ContentPackRepositoryImpl(
        bundled: _FakeBundled(ContentPack.fromJson(_packJson(1, all.take(169).toList()))),
        local: local,
        remote: remote,
      );

  test('ينزّل ٨٨٧٤ سؤال في ٩ دفعات ويعرض تقدّم حقيقي', () async {
    final remote = _FakeRemote(all);
    final local = _FakeLocal();
    final progress = <({int done, int total})>[];
    final changed = await repo(remote, local).refresh(
      'token',
      grade: 5,
      onProgress: (done, total) => progress.add((done: done, total: total)),
    );

    expect(changed, isTrue);
    expect(local.stored!.questions.length, 8874);
    expect(remote.offsets, [0, 1000, 2000, 3000, 4000, 5000, 6000, 7000, 8000]);
    expect(progress.length, 9);
    expect(progress.last.done, 8874);
    expect(progress.last.total, 8874);
    expect(local.partial, isNull, reason: 'الملف المؤقت بيتشال بعد النجاح');
  });

  test('دفعة تفشل مرتين وتنجح في الثالثة: التحميل بيكمل عادي', () async {
    final remote = _FakeRemote(all, failPages: {3: 2});
    final local = _FakeLocal();
    final done = <int>[];
    await repo(remote, local).refresh(
      'token',
      grade: 5,
      onProgress: (d, _) => done.add(d),
    );
    expect(local.stored!.questions.length, 8874);
    expect(done.length, 9);
  });

  test('فشل نهائي: القديم بيفضل شغال والدفعات الناجحة بتتحفظ', () async {
    final remote = _FakeRemote(all, failPages: {5: 99});
    final local = _FakeLocal();
    final oldPack = ContentPack.fromJson(_packJson(1, all.take(169).toList()));
    local.stored = oldPack;

    await expectLater(
      repo(remote, local).refresh('token', grade: 5),
      throwsA(isA<AppFailure>()),
    );
    expect(local.stored!.questions.length, 169, reason: 'القديم ما اتلمسش');
    expect(local.partial!.questions.length, 4000, reason: '٤ دفعات نزلت قبل الفشل');
  });

  test('بعد الفشل بيكمّل من آخر دفعة نجحت مش من الأول', () async {
    final remote = _FakeRemote(all, failPages: {5: 99});
    final local = _FakeLocal();
    await expectLater(
      repo(remote, local).refresh('token', grade: 5),
      throwsA(isA<AppFailure>()),
    );

    remote.failPages.clear();
    remote.offsets.clear();
    await repo(remote, local).refresh('token', grade: 5);
    expect(remote.offsets.first, 4000);
    expect(local.stored!.questions.length, 8874);
  });

  test('السيرفر لسه مفيهوش دالة الصفحات: بيرجع للنداء القديم', () async {
    final remote = _FakeRemote(all, missingPaged: true);
    final local = _FakeLocal();
    final changed = await repo(remote, local).refresh('token', grade: 5);
    expect(changed, isTrue);
    expect(remote.fetchCalls, 1);
    expect(local.stored!.questions.length, 8874);
  });

  test('حالة الاكتمال بتتحفظ مع الملف (مش بترجع بعد إعادة التشغيل)', () {
    final pack = ContentPack.fromJson(_packJson(98, all.take(10).toList()));
    final done = ContentPack(
      version: pack.version,
      label: pack.label,
      schemaVersion: pack.schemaVersion,
      publishedAt: pack.publishedAt,
      subjects: pack.subjects,
      questions: pack.questions,
      characters: pack.characters,
      grade: pack.grade,
      downloaded: true,
    );
    final restored = ContentPack.fromJson(done.toJson());
    expect(restored.downloaded, isTrue);
    expect(restored.questions.length, 10);
    // والبنك الناقص ما يتقراش كإنه كامل.
    final partial = ContentPack.fromJson(_packJson(98, all.take(5).toList()));
    expect(partial.downloaded, isFalse);
  });

  test('تليفون واحد، طالبين: بنك كل طالب بيتنزّل لوحده ويستبدل التاني', () async {
    final remote = _FakeRemote(all);
    final local = _FakeLocal();
    final repository = repo(remote, local);

    // طالب أ (صف ٥) نزّل بنكه.
    await repository.refresh('token', grade: 5, studentId: 'student-a');
    expect(local.stored!.studentId, 'student-a');
    expect(local.stored!.questions.length, 8874);

    // طالب ب دخل من نفس التليفون: ما يشوفش بنك طالب أ خالص.
    final forB = await repository.current(grade: 5, studentId: 'student-b');
    expect(forB.studentId, isNot('student-a'));
    expect(forB.questions.length, isNot(8874),
        reason: 'بنك طالب تاني ما يتقراش');

    // وأول ما طالب ب ينزّل، البنك بيتبدّل لبنكه هو.
    await repository.refresh('token', grade: 5, studentId: 'student-b');
    expect(local.stored!.studentId, 'student-b');
    expect(local.stored!.downloaded, isTrue);
  });

  test('بنك حقيقي (اختياري): التحميل المجزّأ يجمع نفس عدد الأسئلة', () async {
    final path = Platform.environment['PACK_FIXTURE'];
    if (path == null || !File(path).existsSync()) {
      return;
    }
    final json = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final real = (json['questions'] as List).cast<Map<String, dynamic>>();
    final remote = _FakeRemote(real);
    final local = _FakeLocal();
    final sizes = <int>[];
    final stopwatch = Stopwatch()..start();
    await repo(remote, local).refresh(
      'token',
      grade: 5,
      onProgress: (done, total) => sizes.add(jsonEncode(done).length),
    );
    stopwatch.stop();
    expect(local.stored!.questions.length, real.length);
    // ignore: avoid_print
    print('حقيقي: ${real.length} سؤال، ${remote.offsets.length} دفعة، '
        '${stopwatch.elapsedMilliseconds} مللي');
  });
}
