import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1626 : « Box », « Séjour n° », « Dossier N » et « UF N » lus comme la
/// chambre. Personnes inventées, faites de syllabes.
const _reperes = [
  'Box 2 : ', 'box 4 ', 'UF 12 ', 'UF n° 3 : ', 'Séjour n° 4521 : ', //
  'Dossier 24-118 ', 'Dossier n° 2026/45 : ', 'Dossier 318 : ',
];

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  test('patronyme derrière un repère de soin : masqué', () async {
    for (final repere in _reperes) {
      for (final suite in ['', ' dort', ' à revoir', ' chute sans gravité']) {
        final texte = '${repere}Zeltrozel$suite';
        expect(await _masque(texte), isNot(contains('Zeltrozel')),
            reason: texte);
      }
    }
  });

  test('prénom et nom derrière un repère', () async {
    expect(await _masque('Box 2 : Zeltrozel Brenholec dort'),
        'Box 2 : [NOM_1] dort');
  });

  test('témoins inchangés', () async {
    for (final repere in _reperes) {
      for (final suite in ['Pansement', 'Tension à revoir', 'Libre']) {
        // Le numéro d'un dossier peut être masqué par une autre règle : le
        // mot qui le suit reste lisible.
        final masque = await _masque('$repere$suite');
        expect(masque, endsWith(suite));
        expect(masque, isNot(contains('[NOM_')));
      }
    }
    for (final texte in [
      // Sans numéro, ou sans « n° » pour le séjour, ce n'est pas un repère.
      'Le box Zeltrozel est fermé',
      'Séjour 2 Zeltrozel',
      // Le numéro continue : ce n'est pas celui d'un box.
      'UF 12.5 Zeltrozel',
    ]) {
      expect(await _masque(texte), texte);
    }
  });
}
