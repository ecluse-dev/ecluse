import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/adresse_detector.dart';
import 'package:test/test.dart';

/// P2-1884 : une règle « qui remplace » ne raccourcit rien de ce qui était
/// masqué ; le dossier apprend en plus. Données inventées.
void main() {
  Future<(String, String)> deuxPieces(String texte, String suite) async {
    final dossier = Dossier();
    final r = await Ecluse.redact(texte, dossier: dossier);
    final r2 = await Ecluse.redact(suite, dossier: dossier);
    dossier.fermer();
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return (r.maskedText, r2.maskedText);
  }

  // Les cas de la sonde de #2438, que la coupe seule faisait régresser.
  group('la pièce masque comme sans la règle (sonde de #2438)', () {
    for (final (texte, attendu) in [
      (
        'SSIAD du Val M Talnedon, Lucie sous tutelle',
        '[ETABLISSEMENT_1], [NOM_1] sous tutelle'
      ),
      (
        'EHPAD Les Tilleuls M Talnedon, Lucie sous tutelle',
        '[ETABLISSEMENT_1], [NOM_1] sous tutelle'
      ),
      (
        'SSIAD du Val M TALNEDON, Lucie a dormi',
        '[ETABLISSEMENT_1], [NOM_1] a dormi'
      ),
      (
        'Adresse : Centre Hospitalier de Pontarlier\tM TALNEDON, Lucie et '
            'Mme Zelgaf',
        'Adresse : [ETABLISSEMENT_1], [NOM_1] et [NOM_2]'
      ),
    ]) {
      test(texte.replaceAll('\t', '⇥'), () async {
        final (masque, _) = await deuxPieces(texte, 'Rien.');
        expect(masque, attendu);
      });
    }
  });

  test('le nom sous l’adresse est repris dans la pièce suivante', () async {
    final (masque, suite) = await deuxPieces(
        'vu au 12 rue des Lilas Mme Talnedon.', 'Talnedon rappelle.');
    expect(masque, 'vu au [ADRESSE_1].');
    expect(suite, '[NOM_1] rappelle.');
  });

  test('un détecteur appelé seul lit sans la règle', () {
    const texte = 'vu au 12 rue des Lilas Mme Talnedon.';
    final lu = const AdresseDetector().detect(texte).single;
    expect(lu.value, contains('Talnedon'));
  });

  test('un texte où la règle ne joue pas garde sa sortie', () async {
    final (masque, suite) = await deuxPieces(
        'Mme Talnedon habite 12 rue des Lilas.', 'Talnedon rappelle.');
    expect(masque, '[NOM_1] habite [ADRESSE_1].');
    expect(suite, '[NOM_1] rappelle.');
  });
}
