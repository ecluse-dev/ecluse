import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-964 : derrière « Prof », le nom traversait une tabulation ou une espace et
/// avalait la civilité suivante : un seul empan, dont le dossier n'apprenait
/// aucun patronyme. Données synthétiques.
void main() {
  /// Masque [piece] puis [suite] dans le même dossier.
  Future<(String, String)> dossierDeDeux(String piece, String suite) async {
    final dossier = Dossier();
    final a = await Ecluse.redact(piece, dossier: dossier);
    final b = await Ecluse.redact(suite, dossier: dossier);
    expect(dossier.restore(a.maskedText), piece);
    expect(dossier.restore(b.maskedText), suite);
    return (a.maskedText, b.maskedText);
  }

  const x = 'Brivaldet';
  const y = 'Ostrevin';

  group('les deux noms sont appris par le dossier', () {
    for (final entre in [
      '\tMme ',
      ' Mme ',
      '\u00A0Mme ',
      ' Dr ',
      ' Pr ',
      ' Me ',
      ' M. ',
      ' Docteur ',
      ' Maître ',
      ' Prof ',
      '\tDr ',
      '\t',
    ]) {
      for (final prof in ['Prof', 'Prof.', 'PROF']) {
        final piece = '$prof $x$entre$y';
        test(Uri.encodeComponent(piece), () async {
          final (a, b) =
              await dossierDeDeux(piece, 'Bilan : $x absent. Voir $y demain.');
          expect(a, isNot(contains(x)));
          expect(a, isNot(contains(y)));
          expect(b, isNot(contains(x)));
          expect(b, isNot(contains(y)));
        });
      }
    }
  });

  test('le titre qui coupe le nom reste lisible (P2-343)', () async {
    final r = await Ecluse.redact('Prof $x Dr $y');
    expect(r.maskedText, 'Prof [NOM_1] Dr [NOM_2]');
  });

  test('la civilité de genre reste masquée avec le second nom', () async {
    final r = await Ecluse.redact('Prof $x\tMme $y');
    expect(r.maskedText, 'Prof [NOM_1]\t[NOM_2]');
  });

  test('le troisième mot n’est plus laissé en clair', () async {
    final r = await Ecluse.redact('Prof $x Mme Lucie $y');
    expect(r.maskedText, isNot(contains(y)));
  });

  // « Brielle » n'est connu que de la table INSEE : couper à la tabulation
  // laissait le patronyme en clair dans la pièce suivante.
  for (final prenom in ['Lucie', 'Brielle']) {
    // P2-1831 : un jeton par cellule ; le patronyme de la paire reste appris.
    test('« $prenom⇥$x » : un jeton par cellule, patronyme appris', () async {
      final (a, b) =
          await dossierDeDeux('Prof $prenom\t$x', 'Bilan : $x absent.');
      expect(a, 'Prof [NOM_1]\t[NOM_2]');
      expect(b, isNot(contains(x)));
    });
  }

  test(
      'cellule suivante de plusieurs mots : masquée comme avant, rien de '
      'nouveau appris', () async {
    final (a, b) = await dossierDeDeux(
        'Prof $x\tService Cardiologie', 'Bilan : Cardiologie fermée.');
    expect(a, isNot(contains('Cardiologie')));
    expect(b, 'Bilan : Cardiologie fermée.');
  });

  test('une particule suivie d’une tabulation reste masquée', () async {
    final r = await Ecluse.redact('Prof Van\tBrivaldet');
    expect(r.maskedText, 'Prof [NOM_1]\t[NOM_2]');
  });
}
