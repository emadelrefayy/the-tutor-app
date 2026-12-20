import 'character.dart';

/// Characters come from the content pack, never from code. Replacing art or
/// adding a character is a data change.
abstract class CharacterRepository {
  Future<List<Character>> all();

  Future<Character?> byId(String id);
}
