// P2-820 : deux établissements voisins séparés par une espace insécable.
// La lecture ajoutée (P2-462) prolongeait le premier (P2-536) jusque dans le
// second, et les deux lectures sortaient avec un morceau en commun :
// `Ecluse.redact` levait une `RangeError`. Textes inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Séparateurs de la fiche (insécable, insécable fine, tabulation, retour
/// chariot) et leurs voisins.
const _separateurs = {
  'espace': ' ',
  'U+00A0': '\u00A0',
  'U+202F': '\u202F',
  'U+2009': '\u2009',
  'U+3000': '\u3000',
  'tabulation': '\t',
  'retour chariot': '\r',
  'saut de ligne': '\n',
  'retour chariot et saut de ligne': '\r\n',
  'deux U+00A0': '\u00A0\u00A0',
  'U+00A0 et espace': '\u00A0 ',
};

/// `#` est remplacé par le séparateur.
const _modeles = [
  'Foyer Les Tilleuls#Clinique M. Zeltner.',
  'Foyer Les Tilleuls#Clinique Les Ormes.',
  'Foyer#Les Tilleuls#Clinique#Les Ormes#Centre#Les Peupliers.',
  'Clinique Les Ormes#Foyer Les Tilleuls#CMP Les Saules, demain.',
  'EHPAD Les Tilleuls#Clinique Les Ormes#Résidence Les Saules',
];

Future<void> _verifie(String texte) async {
  final r = await Ecluse.redact(texte);
  var fin = 0;
  for (final e in r.entities) {
    expect(e.start, greaterThanOrEqualTo(fin), reason: 'empans disjoints');
    expect(e.end, greaterThan(e.start));
    expect(texte.substring(e.start, e.end) == e.value, isTrue,
        reason: 'la valeur est le passage du texte');
    fin = e.end;
  }
  expect(Ecluse.restore(r.maskedText, r.mapping), texte);
}

void main() {
  for (final s in _separateurs.entries) {
    test('séparateur ${s.key} : empans disjoints, restauration identique',
        () async {
      for (final modele in _modeles) {
        await _verifie(modele.replaceAll('#', s.value));
      }
    });
  }

  test('espace insécable : les deux établissements et le nom sont masqués',
      () async {
    final r =
        await Ecluse.redact('Foyer Les Tilleuls\u00A0Clinique M. Zeltner.');
    for (final mot in ['Tilleuls', 'Clinique', 'Zeltner']) {
      expect(r.maskedText, isNot(contains(mot)));
    }
  });
}
