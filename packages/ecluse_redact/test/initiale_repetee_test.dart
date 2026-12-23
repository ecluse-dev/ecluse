import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/initiale_repetee_detector.dart';
import 'package:test/test.dart';

void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  group('cas masqués', () {
    for (final (nom, texte) in [
      ('liste', 'J. Quorvaux\nP. Belmani\nF. Tessandier'),
      ('puces', '- J. Quorvaux\n- P. Belmani\n- F. Tessandier'),
      ('initiale derrière', 'Quorvaux J.\nBelmani P.\nTessandier F.'),
      ('capitales', 'J. QUORVAUX\nP. BELMANI\nF. TESSANDIER'),
      ('sans point', 'Quorvaux J\nBelmani P\nTessandier F'),
      ('colonne', 'J. Quorvaux\tM\nP. Belmani\tN\nF. Tessandier\tS'),
      ('seconde colonne', 'Lun;J. Quorvaux\nMar;P. Belmani\nMer;F. Tessandier'),
    ]) {
      test(nom, () async {
        final sortie = await masque(texte);
        for (final p in ['quorvaux', 'belmani', 'tessandier']) {
          expect(sortie.toLowerCase(), isNot(contains(p)));
        }
      });
    }
  });

  group('rejets', () {
    const detecteur = InitialeRepeteeDetector();
    for (final (nom, texte) in [
      ('deux lignes', 'J. Quorvaux\nP. Belmani'),
      ('mot unique répété', 'B. Quorvaux\nB. Quorvaux\nB. Quorvaux'),
      ('mots d’étiquette', 'B. Salle\nA. Midi\nC. Repos'),
      ('phrases', 'A. Faire avant midi\nB. Voir avec lui\nC. Dire non'),
      ('colonnes différentes', 'J. Quorvaux;x\nx;P. Belmani\nF. Tessandier;x'),
      ('ligne vide', 'J. Quorvaux\nP. Belmani\n\nF. Tessandier'),
    ]) {
      test(nom, () => expect(detecteur.detect(texte), isEmpty));
    }

    test('sans l’option, « Nom J » est ignoré', () {
      expect(
          const InitialeRepeteeDetector(sansPoint: false)
              .detect('Quorvaux J\nBelmani P\nTessandier F'),
          isEmpty);
    });
  });

  test('positions : seul le patronyme, pas la cellule voisine', () {
    const texte = '- J. Quorvaux\tM\n- P. Le Belmani\tN\n- F. Tessandier\tS';
    final entites = const InitialeRepeteeDetector().detect(texte);
    expect([for (final e in entites) texte.substring(e.start, e.end)],
        ['Quorvaux', 'Le Belmani', 'Tessandier']);
  });
}
