import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../school/presentation/school_type_controller.dart';
import '../domain/content_pack.dart';

/// The pack in use right now for this student's grade: bundled, cached, or
/// freshly downloaded.
///
/// It watches the session, so a student whose grade changed gets their own
/// grade's pack rather than the one left over from before.
final contentPackProvider = FutureProvider<ContentPack>((ref) async {
  final grade = ref.watch(currentSessionProvider)?.grade;
  return ref.watch(contentPackRepositoryProvider).current(grade: grade);
});

/// The same pack, seen by the student's school type: maths and science in the
/// language their school teaches them in. Screens read this one.
final schoolPackProvider = FutureProvider<ContentPack>((ref) async {
  final pack = await ref.watch(contentPackProvider.future);
  final school = ref.watch(schoolTypeProvider);
  if (school == null) return pack;
  return pack.forSchool(school);
});

/// تقدّم التحميل: كام سؤال نزل من كام. null لما مفيش تحميل شغّال.
///
/// الشاشة بتقرأه وتعرض «نزّل ٣ من ٩» بدل سبينر ما بيقولش حاجة.
final contentDownloadProgressProvider =
    StateProvider<({int done, int total})?>((ref) => null);

/// آخر دفعة نجحت قبل ما التحميل يقف. بتفضل بعد الفشل عشان الشاشة تقول
/// «وقف عند الدفعة ٣ من ٩» مش مجرد خطأ.
final contentDownloadStoppedAtProvider =
    StateProvider<({int done, int total})?>((ref) => null);

/// Pulls a newer pack when the server has one. Safe to call on every start:
/// it checks a version number first and downloads only when it changed.
///
/// التنزيل بقى على دفعات (~١٠٠٠ سؤال)، وكل دفعة بتتحفظ على الجهاز فورًا،
/// ولو دفعة فشلت بيتعاد عليها ٣ مرات بتباعد وبيكمّل من آخر دفعة نجحت.
final contentRefreshProvider = FutureProvider<bool>((ref) async {
  final session = ref.watch(currentSessionProvider);
  if (session == null) return false;
  final progress = ref.read(contentDownloadProgressProvider.notifier);
  final stoppedAt = ref.read(contentDownloadStoppedAtProvider.notifier);
  progress.state = null;
  stoppedAt.state = null;
  ({int done, int total})? last;
  try {
    final changed = await ref.watch(contentPackRepositoryProvider).refresh(
          session.token,
          grade: session.grade,
          onProgress: (done, total) {
            last = (done: done, total: total);
            progress.state = (done: done, total: total);
          },
        );
    if (changed) ref.invalidate(contentPackProvider);
    return changed;
  } catch (_) {
    // الفشل بيتسجل قبل ما يتعاد رميه، عشان الشاشة تعرف وقف فين.
    stoppedAt.state = last;
    rethrow;
  } finally {
    progress.state = null;
  }
});
