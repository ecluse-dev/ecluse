// P2-1298 : NDA, ordonnance, accident du travail et carte Vitale. Valeurs
// tirées au hasard (graine 1298), jamais d'un document.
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

final _hasard = Random(1298);

String _chiffres(int n) =>
    [for (var i = 0; i < n; i++) _hasard.nextInt(10)].join();

/// Libellés d'une forme, et son tirage.
final Map<String, (List<String>, String Function())> _formes = {
  'NDA': (
    ['NDA', 'N° NDA', 'NDA n°', 'Numéro de séjour (NDA)', 'Numéro NDA'],
    () => _hasard.nextBool() ? _chiffres(9) : '${_chiffres(2)}-${_chiffres(6)}',
  ),
  'ordonnance': (
    [
      'Ordonnance n°',
      'N° d’ordonnance',
      "Numéro d'ordonnance",
      'N° ordonnance',
      'Numéro de l’ordonnance'
    ],
    () => _hasard.nextBool() ? _chiffres(8) : 'ORD-${_chiffres(6)}',
  ),
  'accident du travail': (
    [
      'N° accident du travail',
      'Numéro d’accident du travail',
      'Accident du travail n°',
      'N° AT',
      'AT n°'
    ],
    () => _hasard.nextBool() ? _chiffres(9) : _chiffres(6),
  ),
  'carte Vitale': (
    [
      'Carte Vitale n°',
      'N° de carte Vitale',
      'N° carte Vitale',
      'Numéro de série de la carte Vitale',
      'Numéro de la carte Vitale'
    ],
    () =>
        _hasard.nextBool() ? '${_chiffres(10)} ${_chiffres(5)}' : _chiffres(20),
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
  'NDA signé avec le prestataire le 12/03/2026.',
  'NDA : à demander au bureau des entrées.',
  'Le NDA du partenaire couvre la période 2026 2027.',
  'NDA 2026 à renvoyer signé.',
  'AT 1 jour, reprise lundi.',
  'AT : 12500 jours perdus sur l’année.',
  'AT en hausse de 3 % en 2026.',
  'Taux AT 2026 : 12345,67 €',
  'N° AT : en attente',
  'Déclaration d’AT sous 48 heures.',
  'Accident du travail : 12500 cas recensés.',
  'Accident du travail le 12/03/2026 à 14h30.',
  'Ordonnance du 12/03/2026 à renouveler.',
  'Ordonnance n° 3 de la série.',
  'Ordonnance n° 2026 à classer.',
  'L’ordonnance de 1945 reste citée.',
  'Ordonnance : 500 mg matin et soir.',
  'Numéro d’ordonnance : illisible.',
  'N° ordonnance manquant sur 12500 boîtes.',
  'Carte Vitale à jour, vérifiée en 2026.',
  'Carte Vitale n° : non présentée',
  'Carte Vitale présentée à 09h45.',
  'La borne de carte Vitale est en panne depuis le 02/02/2027.',
  '12500 cartes Vitale mises à jour cette année.',
  'Numéro de carte Vitale : voir la copie.',
  'Séjour n° 2 de l’année.',
  'Numéro de séjour : à créer à l’admission.',
  'Le séjour a coûté 12500 euros.',
  'Séjour de 2026 à 2027.',
  'AT du 03/02/2026 au 28/04/2026.',
  'NDA : 2 signataires.',
  'Ordonnance n° 12/03/2026',
  'N° AT 2025-2026 : bilan annuel.',
  'ORDONNANCE DE SORTIE DU 12/03/2026',
  'Carte Vitale : 1 sur 2 manquante.',
  'Ordonnances reçues : 45000.',
  'Accident de trajet n° 2 cette semaine.',
  'Atelier à 10h15, AT signalé au cadre.',
  'Réunion NDA salle 12.',
  'Prix : 12345 € sur ordonnance.',
];

const _debuts = ['', '- ', 'Note : ', 'À 14h30, ', 'Rappel. '];

void main() {
  test('200 valeurs derrière leur libellé : aucune en clair', () {
    final clair = <String, int>{};
    for (final MapEntry(key: nom, value: (libelles, tirage))
        in _formes.entries) {
      for (var i = 0; i < 50; i++) {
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
    const texte = 'Carte Vitale n° 1234567890 12345, à vérifier.';
    final lu = _detecteur.detect(texte).single;
    expect(lu.value, '1234567890 12345');
    expect(texte.substring(lu.start, lu.end), lu.value);
  });
}
