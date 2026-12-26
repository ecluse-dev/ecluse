// P2-1297 : numéro fiscal, INE, numéro d'étudiant, MSA et pension. Valeurs
// tirées au hasard (graine 1297), jamais d'un document.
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

final _hasard = Random(1297);

String _chiffres(int n) =>
    [for (var i = 0; i < n; i++) _hasard.nextInt(10)].join();

String _lettre() => 'ABCDEFGHJKLMNPRSTVWXYZ'[_hasard.nextInt(22)];

/// Libellés d'une forme, et son tirage.
final Map<String, (List<String>, String Function())> _formes = {
  'numéro fiscal': (
    [
      'N° fiscal',
      'Numéro fiscal',
      'Numéro fiscal de référence',
      'Identifiant fiscal'
    ],
    () => _hasard.nextBool()
        ? '${_chiffres(2)} ${_chiffres(2)} ${_chiffres(3)} ${_chiffres(3)} '
            '${_chiffres(3)}'
        : _chiffres(13),
  ),
  'INE': (
    ['INE', 'N° INE', 'Numéro INE', 'Identifiant national étudiant'],
    () => _hasard.nextBool()
        ? '${_chiffres(10)}${_lettre()}'
        : '${_chiffres(9)}${_lettre()}${_lettre()}',
  ),
  'étudiant': (
    [
      'N° étudiant',
      'Numéro d’étudiant',
      "Numéro d'étudiante",
      'N° national d’étudiant'
    ],
    () => _chiffres(8),
  ),
  'MSA': (
    ['N° MSA', 'Numéro MSA', 'MSA n°', 'Numéro de MSA'],
    () => _hasard.nextBool()
        ? '1 ${_chiffres(2)} ${_chiffres(2)} ${_chiffres(2)} ${_chiffres(3)} '
            '${_chiffres(3)}'
        : _chiffres(13),
  ),
  'pension': (
    [
      'N° de pension',
      'Numéro de pension',
      'Pension n°',
      'Numéro de pension de retraite'
    ],
    () => _hasard.nextBool() ? '${_chiffres(7)} ${_lettre()}' : _chiffres(8),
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
  'Revenu fiscal de référence : 25430',
  'Revenu fiscal de référence 2025 : 25 430 €',
  'Avis fiscal 2026 reçu au service.',
  'Année fiscale : 2025 2026',
  'Pension de 1250 € par mois.',
  'Pension alimentaire : 35000 euros sur la période.',
  'La pension de réversion sera versée le 05/01/2027.',
  'Pension complète à 12500 F en 1998.',
  'Pension n° 3 : chambre double.',
  'MSA : 12500 adhérents dans le département.',
  'La MSA a versé 12500 € en 2026.',
  'Numéro MSA : à demander',
  'Numéro MSA : voir le courrier du 12/03/2026.',
  'N° étudiant : voir la carte.',
  'INE : en attente de l’université.',
  'L’INE a publié 125000 logements vacants.',
  'Étudiant en 2e année, promotion 2026.',
  'Numéro d’étudiants inscrits : 12500 personnes.',
  'Le nombre d’étudiants est de 45000 cette année.',
  'Salle étudiante 12 réservée à 14h30.',
  'Stage étudiant du 03/02/2026 au 28/04/2026.',
  'Contrôle fiscal prévu en 2027.',
  'Crédit d’impôt fiscal : 15000 €',
  'Abattement fiscal de 10000 euros.',
  'Exercice fiscal 2025-2026 clos.',
  'Pension : 180000 € de budget annuel.',
  'Pensionnaires présents : 45 sur 50.',
  'Cotisation MSA 2026 : 12345,67 €',
  'La fiche INE 2024 recense 68000000 habitants.',
  'Numéro fiscal : non communiqué.',
  'N° de pension : à compléter avant le 15/01/2027.',
  'Numéro de pension famille : 0 place libre.',
  'MSA ouverte de 9h00 à 12h00.',
  'Tarif pension 2026 : 24500 EUR',
  'INE 2e trimestre : hausse de 12000 emplois.',
  'Le service fiscal répond au guichet 4.',
  'Indice fiscal 123456 points.',
  'Numéro étudiant perdu, nouvelle carte le 02/02/2027.',
  'Pension versée depuis 2019 2020.',
  'Étudiants accueillis : 150000 en France.',
];

const _debuts = ['', '- ', 'Note : ', 'À 14h30, ', 'Rappel. '];

void main() {
  test('200 valeurs derrière leur libellé : aucune en clair', () {
    final clair = <String, int>{};
    for (final MapEntry(key: nom, value: (libelles, tirage))
        in _formes.entries) {
      for (var i = 0; i < 40; i++) {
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

  test('200 témoins : 2 % au plus sont touchés', () {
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
    // Par numéro de témoin, jamais par texte.
    expect(touches.length * _debuts.length, lessThanOrEqualTo(4),
        reason: 'témoins $touches');
  });

  test('positions : la valeur, ni le libellé ni la suite', () {
    const texte = 'N° fiscal : 30 23 567 890 123, à vérifier.';
    final lu = _detecteur.detect(texte).single;
    expect(lu.value, '30 23 567 890 123');
    expect(texte.substring(lu.start, lu.end), lu.value);
  });
}
