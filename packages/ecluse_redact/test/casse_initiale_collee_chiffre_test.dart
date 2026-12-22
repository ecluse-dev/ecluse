import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/casse.dart';
import 'package:test/test.dart';

// P2-885, reprise (décision 249) : un nom collé à un chiffre (appel de note,
// OCR) compte encore pour la casse. Sinon le texte passait en « minuscules »,
// où l'initiale derrière une étiquette n'est plus cherchée. Cas et sorties
// attendues (celles de la base) : rapport de sonde de la PR #1398.

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  const cas = {
    'Signé : J.Martin1': 'Signé : [NOM_1]1',
    'Signé: J.Martin1\nFin de note.': 'Signé: [NOM_1]1\nFin de note.',
    'Vu par : J.Martin2': 'Vu par : [NOM_1]2',
    'Référent : M.Petit/2': 'Référent : [NOM_1]/2',
    'Auteur : J.Vasperlac1': 'Auteur : [NOM_1]1',
    'Signé : J.Martin1\nTél 06 39 98 41 27':
        'Signé : [NOM_1]1\nTél [TELEPHONE_1]',
    'Rédigé par : S.Perrot12': 'Rédigé par : [NOM_1]12',
    '  Validé par : P.Boulanger1 ': '  Validé par : [NOM_1]1 ',
    'Signé : J.Martin1, IDE': 'Signé : [NOM_1]1, IDE',
    'Signé : J.Martin1\nMerci de contacter brilmon demain.':
        'Signé : [NOM_1]1\nMerci de contacter brilmon demain.',
    // Nom fait des seules lettres que l'OCR confond : plus de lettres que de
    // chiffres, ce n'est pas un nombre.
    'Signé : J.Oli1': 'Signé : [NOM_1]1',
    // Patronyme qui est aussi un mois : seul le « O » de la date maintenait la
    // casse ordinaire.
    'Signé : J.Avril\nVu le 12/O3/1950.': 'Signé : [NOM_1]\nVu le 12/O3/1950.',
    'Vu par : S.Mars(1)\nréf O3': 'Vu par : [NOM_1](1)\nréf O3',
  };

  for (final MapEntry(key: texte, value: attendu) in cas.entries) {
    test('« ${texte.replaceAll('\n', '⏎')} » reste masqué', () async {
      expect(await _masque(texte), attendu);
    });
  }

  // Les quatre masquages à tort nouveaux du rapport : ces jetons portent une
  // lettre que l'OCR ne confond pas avec « 0 » ou « 1 ».
  const intacts = [
    'Retour à l’ehpad prévu, fiche A4.',
    'Suivi au centre hospitalier, unité U2.',
    'Sortie de l’hôpital de jour en R2.',
    'Le SSIAD passe pour la B12.',
  ];
  for (final texte in intacts) {
    test('« $texte » n’est pas masqué', () async {
      expect(await _masque(texte), texte);
    });
  }

  test('un jeton à chiffres ordinaire compte pour la casse', () {
    for (final jeton in ['A4', 'H24', 'B12', 'R2', 'Martin1', 'Oli1']) {
      expect(
          casseDuTexte('voir la fiche $jeton ce matin.'), CasseTexte.ordinaire,
          reason: jeton);
    }
  });
}
