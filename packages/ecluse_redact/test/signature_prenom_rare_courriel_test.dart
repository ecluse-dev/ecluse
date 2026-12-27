import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1482 : un courriel seul sous « Prénom Nom » à prénom rare. Personnes
/// inventées, adresse en « .test ».
void main() {
  const noms = ['Famata Drizorba', 'Louwan Quibaba', 'Rakhim Zorguequi'];
  const mail = 'contact@exemple.test';

  test('après « -- » et en tête, le nom est masqué', () async {
    for (final n in noms) {
      for (final texte in [
        'Voici le document.\n\n--\n$n\n$mail',
        '$n\n$mail\n\nVoici le document.',
      ]) {
        final r = await Ecluse.redact(texte);
        for (final mot in n.split(' ')) {
          expect(r.maskedText, isNot(contains(mot)), reason: texte);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
  });

  test('une enseigne au-dessus d’un courriel reste lisible', () async {
    for (final ligne in ['Verte Rive', 'Atelier Zorguequi', 'Grande Halle']) {
      final r = await Ecluse.redact('Voici le document.\n\n--\n$ligne\n$mail');
      expect(r.maskedText, contains(ligne));
    }
  });
}
