import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1586 : un prénom absent de la liste écrite, puis un patronyme en « M’ »
/// ou « N’ » devant une consonne, laissait les deux en clair. Noms inventés.
void main() {
  for (final nom in ['N’Zorel', "M'Bakou", 'N’ZOREL', "M'BAKOU", 'M’Barek']) {
    for (final prenom in ['Mathéo', 'Timéo', 'Tiago']) {
      test('« $prenom $nom » est masqué', () async {
        final texte = 'Bilan de $prenom $nom ce matin.';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, 'Bilan de [NOM_1] ce matin.');
        final e = r.entities.single;
        expect(texte.substring(e.start, e.end), '$prenom $nom');
      });
    }
  }

  // Élision d'un pronom (voyelle, h, y) et parler : rien ne change.
  for (final texte in [
    "Mathéo M'appelle à midi.",
    'Mathéo N’oubliez pas la douche.',
    'Timéo N’HÉSITE pas.',
    'Timéo M’y conduit.',
    "Tiago M'Sieur passe demain.",
    'Tiago M’DAME passe demain.',
    'Tiago N’ est pas venu.',
  ]) {
    test('reste lisible : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte);
    });
  }
}
