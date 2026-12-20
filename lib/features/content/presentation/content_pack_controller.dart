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

/// Pulls a newer pack when the server has one. Safe to call on every start:
/// it checks a version number first and downloads only when it changed.
final contentRefreshProvider = FutureProvider<bool>((ref) async {
  final session = ref.watch(currentSessionProvider);
  if (session == null) return false;
  final changed = await ref
      .watch(contentPackRepositoryProvider)
      .refresh(session.token, grade: session.grade);
  if (changed) ref.invalidate(contentPackProvider);
  return changed;
});
