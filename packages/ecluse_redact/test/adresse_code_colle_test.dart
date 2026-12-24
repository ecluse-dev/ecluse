import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1059 (voie 1) : cinq chiffres collés à une lettre ou à un tiret, suivis
/// d'un mot courant, ne sont pas un code postal. Un mot inconnu reste masqué.
/// Données synthétiques.
void main() {
  const codes = ['Dossier N° B12345', 'Réf. X-12345', 'N° X12345'];
  const debuts = [
    'Quor', 'Zel', 'Bramm', 'Vau', 'Tasqu', 'Mirv', 'Olgr', 'Penv', 'Dru', //
    'Harz',
  ];
  const fins = ['vaux', 'ande', 'iquet', 'oreau', 'uzzi'];
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f',
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  for (final code in codes) {
    test('« $code <nom> » : 0 nom en clair, sur 50', () async {
      for (final nom in noms) {
        for (final texte in [
          '$code $nom, vu ce matin.',
          '$code Examen $nom, vu ce matin.',
          'Mme $nom est venue.\n$code $nom, vu ce matin.',
        ]) {
          expect(await masque(texte), isNot(contains(nom)), reason: texte);
        }
      }
    });

    test('« $code <mot courant> » reste lisible', () async {
      for (final mot in [
        'Examen',
        'EXAMEN',
        'Protocole',
        'Résultat',
        'Facture'
      ]) {
        for (final suite in ['.', ', vu ce matin.', '']) {
          final texte = '$code $mot$suite';
          final sortie = await masque(texte);
          expect(sortie, isNot(contains('[ADRESSE_')), reason: texte);
          expect(sortie, endsWith(' $mot$suite'), reason: texte);
        }
      }
    });
  }

  test('préfixes de pays et de courrier : inchangés', () async {
    for (final texte in [
      'F12345 Examen', 'F-12345 Examen', 'FR-12345 Examen', 'D-12345 Examen', //
      'CS-12345 Examen', 'BP-12345 Examen', 'CP-12345 Examen',
      'TSA-12345 Examen',
      'ZA-12345 Examen', 'ZI-12345 Examen', 'ZAC-12345 Examen',
      'CS 12345 Examen', 'BP 12345 Examen',
      '12345 Examen',
    ]) {
      expect(await masque(texte), isNot(contains('12345')), reason: texte);
    }
  });

  test('décision 288 : les chiffres du code restent masqués', () async {
    for (final code in codes) {
      expect(await masque('$code Examen.'), isNot(contains('12345')));
    }
  });
}
