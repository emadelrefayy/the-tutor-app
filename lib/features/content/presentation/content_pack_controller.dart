import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/content_pack.dart';

/// The pack in use right now: bundled, cached, or freshly downloaded.
final contentPackProvider = FutureProvider<ContentPack>((ref) async {
  return ref.watch(contentPackRepositoryProvider).current();
});

/// Pulls a newer pack when the server has one. Safe to call on every start:
/// it checks a version number first and downloads only when it changed.
final contentRefreshProvider = FutureProvider<bool>((ref) async {
  final session = ref.watch(currentSessionProvider);
  if (session == null) return false;
  final changed =
      await ref.watch(contentPackRepositoryProvider).refresh(session.token);
  if (changed) ref.invalidate(contentPackProvider);
  return changed;
});
