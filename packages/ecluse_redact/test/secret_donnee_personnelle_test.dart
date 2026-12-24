import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Une donnée personnelle derrière « jeton », « token » ou « secret » garde son
// type et revient à la restauration (P2-1032). Toutes les valeurs sont
// inventées.

const _valeurs = {
  'ilda.z1957@exemple.fr': 'EMAIL',
  'Marie.Durand1987@exemple.fr': 'EMAIL',
  'FR0730004008170001234567890': 'IBAN',
  'FR07-3000-4008170001234567890': 'IBAN',
  '1.85.05.2A.123.456.33': 'NIR',
};

void main() {
  test('la valeur garde son type et revient à la restauration', () async {
    for (final libelle in ['token : ', 'jeton=', 'Le secret ']) {
      for (final v in _valeurs.entries) {
        final texte = '$libelle${v.key}';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, '$libelle[${v.value}_1]', reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
  });

  test('une valeur faite de mots reste masquée en entier', () async {
    for (final texte in [
      'secret: Soleil-Jardin-2026-Maison',
      'jeton Zorvanec-Ilda-1957',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, endsWith('[SECRET_1]'), reason: texte);
      expect(r.maskedText, isNot(contains('Zorvanec')));
      expect(r.maskedText, isNot(contains('Soleil')));
    }
  });
}
