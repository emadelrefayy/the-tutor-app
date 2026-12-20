import 'package:supabase_flutter/supabase_flutter.dart';

/// A typed call to a Postgres function.
///
/// There is no table client and no query builder in this app on purpose. Every
/// read and every write is a SECURITY DEFINER function in the `v2` schema that
/// checks a session token or the teacher key itself. A table the app can query
/// is a table whose rules live in a policy somebody can forget to write; a
/// function keeps the rule next to the data it protects, and it means the
/// publishable key can only ever do what these functions allow.
///
/// The generic parameter on [call] is what turns the function's JSON into a
/// model, so a change in shape fails here instead of somewhere in a widget.
class TypedRpc {
  TypedRpc(this._client);

  final SupabaseClient _client;

  Future<T> call<T>(
    String fn, {
    Map<String, dynamic> params = const {},
    required T Function(Object? data) parse,
  }) async {
    final data = await _client.rpc(fn, params: params);
    return parse(data);
  }

  Future<void> callVoid(String fn, {Map<String, dynamic> params = const {}}) async {
    await _client.rpc(fn, params: params);
  }
}
