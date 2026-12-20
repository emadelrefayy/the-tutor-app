import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errors/app_failure.dart';
import 'typed_client.dart';

/// The one Supabase client for the app. `Supabase.initialize` runs in main()
/// before the widget tree, and only when AppConfig has both values.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

/// Typed function calls. Students only ever reach data through these.
final typedRpcProvider = Provider<TypedRpc>((ref) {
  return TypedRpc(ref.watch(supabaseClientProvider));
});

/// A small wrapper so callers get AppFailure instead of raw Postgrest errors.
Future<T> guardServerCall<T>(Future<T> Function() call) async {
  try {
    return await call();
  } catch (error) {
    throw AppFailure.fromServer(error);
  }
}
