/// P2-1162 (décision 308) : « MME QUORVAUX EST LÀ. QUORVAUX RAPPELLE. » Un nom
/// en « -AUX » que la mention avait avalé avec la suite n'était appris par
/// personne. Phrases et noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const debuts = [
  'QUOR', 'ZEL', 'BRE', 'DROU', 'KEL', 'MARV', 'OUDR', 'PLOV', 'VAUQ', 'SIR', //
  'TREB', 'CHARV', 'PERR', 'MORV', 'BELV', 'FAUC', 'GRIV', 'HAUDR', 'ZERB',
  'ALV',
];

const fins = [
  'VAUX',
  'NAUX',
  'DAUX',
  'EAUX',
  'BAUX',
  'TAUX',
  'RAUX',
  'LAUX',
  'MAUX',
  'CAUX',
];

final noms = [
  for (final d in debuts)
    for (final f in fins) '$d$f',
];

const formes = [
  'MME {} EST LÀ.',
  'M. {} DORT.',
  'MONSIEUR {} EST SORTI.',
  'M. JEAN {} DORT.',
  'MME {} EST PARTIE.',
];

/// Mots courants en « -AUX » derrière une civilité, suivis d'un verbe.
const courants = [
  'TRAVAUX', 'JOURNAUX', 'LOCAUX', 'ANIMAUX', 'CHEVAUX', 'HOPITAUX', //
  'BUREAUX', 'BOCAUX', 'CANAUX', 'SIGNAUX', 'METAUX', 'VEGETAUX', //
  'CRISTAUX', 'MATERIAUX', 'VITRAUX', 'EMAUX', 'CADEAUX', 'BATEAUX', //
  'CHATEAUX', 'GATEAUX', 'COUTEAUX', 'MARTEAUX', 'MANTEAUX', 'PLATEAUX', //
  'RIDEAUX', 'TABLEAUX', 'NIVEAUX', 'RESEAUX', 'OISEAUX', 'CISEAUX', //
  'MORCEAUX', 'DRAPEAUX', 'ANNEAUX', 'PANNEAUX', 'ROULEAUX', 'BANDEAUX', //
  'TUYAUX', 'NOYAUX', 'BEAUX', 'NOUVEAUX', 'JUMEAUX', 'ROYAUX', 'MORAUX', //
  'DORSAUX', 'CENTRAUX', 'NORMAUX', 'MEDICAUX', 'SOCIAUX', 'VITAUX', //
  'DENTAUX', 'FRONTAUX', 'ABDOMINAUX', 'VOCAUX', 'NATIONAUX', 'MUNICIPAUX',
];

Future<String> masque(String t, [Dossier? d]) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

void main() {
  test('200 noms en -AUX : 0 en clair, dans le texte et la pièce suivante',
      () async {
    final dansLeTexte = <int>[];
    final suivantes = <int>[];
    for (final (i, nom) in noms.indexed) {
      final phrase = formes[i % formes.length].replaceFirst('{}', nom);
      final d = Dossier();
      final premier = await masque('$phrase $nom RAPPELLE.', d);
      if (premier.contains(nom)) dansLeTexte.add(i);
      final second = await masque('VU $nom. IL NE FAUT PAS LA LEVER.', d);
      if (second.contains(nom)) suivantes.add(i);
      expect(second, contains('NE FAUT PAS LA LEVER'), reason: 'cas $i');
    }
    expect(noms.toSet(), hasLength(200));
    expect(dansLeTexte, isEmpty);
    expect(suivantes, isEmpty);
  });

  test('mots courants en -AUX : la mention suivante reste lisible', () async {
    var masques = 0;
    for (final mot in courants) {
      final sortie = await masque('M. $mot EST LÀ. LES $mot SONT PRÊTS.');
      if (!sortie.contains('LES $mot')) masques++;
    }
    expect(masques, 0);
  });
}
