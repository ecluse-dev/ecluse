// P2-1299 : contrat, bail, locataire, abonné, licence, casier et lecteur.
// Valeurs tirées au hasard (graine 1299), jamais d'un document.
import 'dart:math';

import 'package:ecluse_redact/src/heuristics/identifiant_detector.dart';
import 'package:test/test.dart';

const _detecteur = IdentifiantDetector();

/// Faux si un chiffre ou une lettre de `texte[debut, fin)` reste lisible.
bool _masquee(String texte, int debut, int fin) {
  final trouves = _detecteur.detect(texte);
  for (var i = debut; i < fin; i++) {
    if (!RegExp('[A-Za-z0-9]').hasMatch(texte[i])) continue;
    if (!trouves.any((e) => e.start <= i && i < e.end)) return false;
  }
  return true;
}

final _hasard = Random(1299);

String _chiffres(int n) =>
    [for (var i = 0; i < n; i++) _hasard.nextInt(10)].join();

String _numero() => _hasard.nextBool() ? _chiffres(8) : 'AB-${_chiffres(6)}';

/// Libellés d'une forme, et son tirage.
final Map<String, (List<String>, String Function())> _formes = {
  'contrat': (
    ['N° de contrat', 'Numéro de contrat', 'Contrat n°', 'N° contrat'],
    _numero,
  ),
  'bail': (
    ['N° de bail', 'Numéro de bail', 'Bail n°', 'Numéro du bail'],
    _numero,
  ),
  'locataire': (
    ['N° de locataire', 'Numéro de locataire', 'Locataire n°', 'N° locataire'],
    _numero,
  ),
  'abonné': (
    ['N° d’abonné', "Numéro d'abonnée", 'Abonné n°', 'N° d’abonnement'],
    _numero,
  ),
  'licence': (
    [
      'N° de licence',
      'Numéro de licence',
      'Licence n°',
      'Numéro de licence sportive'
    ],
    _numero,
  ),
  'casier': (
    ['N° de casier', 'Numéro de casier', 'Casier n°', 'N° casier'],
    () => _chiffres(3 + _hasard.nextInt(3)),
  ),
  'lecteur': (
    [
      'N° de lecteur',
      'Numéro de lecteur',
      'Lecteur n°',
      'N° de carte de lecteur'
    ],
    _numero,
  ),
};

/// Les cinq écritures de la mesure P2-1288, et trois de plus.
final List<String Function(String, String)> _ecritures = [
  (l, v) => '$l : $v',
  (l, v) => '$l $v',
  (l, v) => '$l est le $v.',
  (l, v) => 'Merci de rappeler le ${l[0].toLowerCase()}${l.substring(1)} $v '
      'dans le courrier.',
  (l, v) => 'Dossier suivi ($l : $v), à relancer.',
  (l, v) => '$l\t$v',
  (l, v) => '${l.toUpperCase()} : $v',
  (l, v) => '$l : $v, reçu le 05/01/2027.',
];

/// Écrits avant la règle : rien ici ne désigne une personne.
const _temoins = [
  'Contrat de 35 h à partir de lundi.',
  'Contrat de 12 mois, 2026 2027.',
  'Contrat n° 2 de l’année.',
  'Contrat : 35000 euros annuels.',
  'Numéro de contrat : à retrouver.',
  'CDD : contrat du 12/03/2026 au 28/04/2026.',
  'Licence 3 en cours.',
  'Licence 2024 2025 obtenue.',
  'Licence IV à renouveler.',
  'Licence : 12500 euros par an.',
  '12500 licences vendues cette année.',
  'Numéro de licence : en cours de délivrance.',
  'Casier 3 à vider.',
  'Casier n° 3 cassé.',
  'Casiers 12 à 24 réservés.',
  'Casier judiciaire demandé le 12/03/2026.',
  'Nombre de casiers : 250',
  'N° de casier : à attribuer.',
  'Le bail de 2026 court sur 9 ans.',
  'Bail n° 2 signé.',
  'Loyer du bail : 12500 € par an.',
  'Numéro de bail : voir l’avenant du 02/02/2027.',
  'Le locataire doit 12500 euros.',
  'Locataire depuis 2019.',
  '45000 locataires concernés.',
  'Locataire n° 1 : absent.',
  'Abonné depuis le 12/03/2026.',
  'Abonnement de 12500 € par an.',
  'Numéro d’abonnés : 45000 personnes.',
  'Abonnement n° 2 offert.',
  'Le lecteur de badge 12 est en panne.',
  'Lecteur DVD salle 2, commande 2026.',
  'Lecteur n° 2 à remplacer.',
  '12500 lecteurs par mois.',
  'Courrier des lecteurs page 12.',
  'Contrat n° 12/03/2026',
  'N° de contrat : 2025-2026',
  'Bail commercial 3 6 9.',
  'CONTRAT DE SÉJOUR DU 12/03/2026',
  'Réunion contrat d’objectifs à 14h30, salle 12.',
];

const _debuts = ['', '- ', 'Note : ', 'À 14h30, ', 'Rappel. '];

void main() {
  test('210 valeurs derrière leur libellé : aucune en clair', () {
    final clair = <String, int>{};
    for (final MapEntry(key: nom, value: (libelles, tirage))
        in _formes.entries) {
      for (var i = 0; i < 30; i++) {
        final valeur = tirage();
        final texte = _ecritures[i % _ecritures.length](
            libelles[(i ~/ 8 + i) % libelles.length], valeur);
        final debut = texte.indexOf(valeur);
        if (!_masquee(texte, debut, debut + valeur.length)) {
          clair[nom] = (clair[nom] ?? 0) + 1;
        }
      }
    }
    expect(clair, isEmpty);
  });

  test('200 témoins : aucun de plus que ceux que `main` touchait', () {
    final touches = <int>{};
    var n = 0;
    for (var i = 0; i < _temoins.length; i++) {
      for (final debut in _debuts) {
        n++;
        if (_detecteur.detect('$debut${_temoins[i]}').isNotEmpty) {
          touches.add(i);
        }
      }
    }
    expect(n, 200);
    // Le témoin 36 (« N° de contrat : » et deux années) était déjà masqué
    // avant P2-1299, par la lecture de P2-57 : il est gardé tel quel.
    // Par numéro de témoin, jamais par texte.
    expect(touches, {36});
  });

  test('positions : la valeur, ni le libellé ni la suite', () {
    const texte = 'N° de licence 1234567, à vérifier.';
    final lu = _detecteur.detect(texte).single;
    expect(lu.value, '1234567');
    expect(texte.substring(lu.start, lu.end), lu.value);
  });
}
