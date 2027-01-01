import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1770 : les titres de colonnes se comparent sans accent, sans casse et
/// sans rien d'autre que les lettres. La lecture ne passe plus par une
/// expression régulière par caractère : ces formes fixent ce qu'elle garde.
/// Tout est inventé.
void main() {
  for (final (nom, prenom) in const [
    ('NOM', 'PRÉNOM'),
    ('Nom.', 'Pré-nom :'),
    ('(NOM)', 'Prenom 2'),
    ('NÖM', 'PRÈNÔM'),
  ]) {
    test('« $nom » et « $prenom » ouvrent leurs colonnes', () async {
      final m = (await Ecluse.redact('$nom\t$prenom\tService\n'
              'QUORVAUX\tLucie\tPharmacie'))
          .maskedText;
      expect(m, isNot(contains('QUORVAUX')));
      expect(m, isNot(contains('Lucie')));
    });
  }
}
