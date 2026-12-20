import '../../content/domain/content_pack_repository.dart';
import '../domain/character.dart';
import '../domain/character_repository.dart';

class CharacterRepositoryImpl implements CharacterRepository {
  CharacterRepositoryImpl(this._content);

  final ContentPackRepository _content;

  @override
  Future<List<Character>> all() async {
    final pack = await _content.current();
    return pack.characters;
  }

  @override
  Future<Character?> byId(String id) async {
    final characters = await all();
    for (final character in characters) {
      if (character.id == id) return character;
    }
    return null;
  }
}
