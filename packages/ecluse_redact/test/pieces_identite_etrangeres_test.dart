import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1018 : pièces d'identité étrangères ou à libellé long. Valeurs inventées,
/// tirées avec une graine fixe : 200 par libellé, aucun caractère de la valeur
/// ne doit rester en clair. Le libellé est obligatoire ; les témoins (phrases
/// qui portent le libellé sans numéro) restent lisibles à 95 % au moins.
const _lettres = 'ABCDEFGHJKLMNPRSTUVWXYZ';

String _c(Random r, int n) =>
    [for (var i = 0; i < n; i++) r.nextInt(10)].join();
String _l(Random r, int n) =>
    [for (var i = 0; i < n; i++) _lettres[r.nextInt(_lettres.length)]].join();

/// Formes de valeur : permis, SSN, passeport, numéro d'assurance nationale.
final Map<String, List<String Function(Random)>> _formes = {
  'permis': [
    (r) => '${_l(r, 1)}${_c(r, 2)}-${_c(r, 4)}-${_c(r, 3)}-${_c(r, 2)}',
    (r) => '${_l(r, 5)}${_c(r, 6)}${_l(r, 2)}${_c(r, 1)}${_l(r, 2)}',
    (r) => '${_c(r, 3)} ${_c(r, 3)} ${_c(r, 3)}',
  ],
  'ssn': [
    (r) => '${_c(r, 3)}-${_c(r, 2)}-${_c(r, 4)}',
    (r) => '${_c(r, 3)} ${_c(r, 2)} ${_c(r, 4)}',
    (r) => _c(r, 9),
  ],
  'passeport': [
    (r) => '${_c(r, 2)}${_l(r, 2)}${_c(r, 5)}',
    (r) => '${_l(r, 1)}${_c(r, 7)}',
    (r) => '${_l(r, 2)} ${_c(r, 7)}',
    (r) => _c(r, 9),
  ],
  'nino': [
    (r) => '${_l(r, 2)} ${_c(r, 2)} ${_c(r, 2)} ${_c(r, 2)} ${_l(r, 1)}',
    (r) => '${_l(r, 2)}${_c(r, 6)}${_l(r, 1)}',
  ],
};

/// Libellé avec son séparateur (la valeur suit), et la famille de valeurs.
const _libelles = <String, String>{
  'Numéro de permis de conduire, ': 'permis',
  'Numéro du permis de conduire : ': 'permis',
  'Permis de conduire britannique n° ': 'permis',
  "Driver's license number: ": 'permis',
  'driving licence no. ': 'permis',
  '"drivers_license_number": "': 'permis',
  'SSN ': 'ssn',
  'SSN: ': 'ssn',
  'His SSN is ': 'ssn',
  'Social security number: ': 'ssn',
  'ssn=': 'ssn',
  'passport number ': 'passeport',
  'Passport No: ': 'passeport',
  '<passportNumber>': 'passeport',
  'Numéro de passeport, ': 'passeport',
  'Passeport britannique : ': 'passeport',
  'N° de passeport du salarié : ': 'passeport',
  'numéro de sécurité sociale : ': 'nino',
  'Numéro de sécurité sociale étranger : ': 'nino',
  'National Insurance number: ': 'nino',
  'N° de sécurité sociale britannique ': 'nino',
};

const _suites = ['', '.', ' à vérifier.', ', Mme Quorvaux.', '\nMerci.'];

/// Phrases qui portent le libellé sans numéro de pièce.
const _temoins = <String>[
  'Le numéro de sécurité sociale est obligatoire.',
  'Numéro de sécurité sociale : 15 chiffres',
  'Numéro de sécurité sociale : à compléter',
  'Numéro de sécurité sociale, voir page 12.',
  'N° de sécurité sociale demandé le 12/03/2026',
  'Passport number required',
  'passport number: to be completed',
  'Passport, 2 photos and 1 form',
  'Passport: expires 2031-04-12',
  'Passport: 2024-2029',
  'Passport fee: 120 EUR',
  'Numéro de passeport : non communiqué',
  'Numéro de passeport, 2 jours de délai.',
  'Passeport britannique : valable jusqu’au 04/2031',
  'Passeport : 12 000 euros de frais de mission',
  'Permis de conduire : catégorie B',
  'Permis de conduire obtenu le 12/03/2015',
  'Permis de conduire : 12 points',
  'Permis de conduire : 12 mars 2015',
  'Permis de conduire, 125000 € de budget',
  'Numéro de permis de conduire, 3 semaines de délai',
  "Driver's license: class B since 2015",
  "Driver's license: yes",
  'SSN: to be completed',
  'SSN 2024 annual report',
  'The SSN has 9 digits.',
  'Social security budget: 1 200 000 EUR',
  'Social security: 2024 2025',
  'National insurance: 12.5 % rate',
  'National Insurance number: unknown',
  'Carte d’identité : valide',
  'Pièce d’identité : à présenter à 14h30',
  'Numéro d’assurance : voir le contrat 2026',
  'Passport control opens at 6:30, gate 12.',
  'Le permis de conduire coûte 1500 euros.',
  'Social security office, room 204, 2nd floor',
  'Passeport : renouvellement prévu en 2027',
  'SSN verification took 3 days in 2025',
  'Numéro de sécurité sociale : NIR non communiqué',
  'Permis de conduire : voir dossier 12',
];

bool _couvert(String texte, String valeur, RedactResult r) {
  final debut = texte.indexOf(valeur);
  for (var i = debut; i < debut + valeur.length; i++) {
    if (' -'.contains(texte[i])) continue;
    if (!r.entities.any((e) => e.start <= i && i < e.end)) return false;
  }
  return true;
}

void main() {
  for (final MapEntry(key: libelle, value: famille) in _libelles.entries) {
    test('200 valeurs derrière « $libelle »', () async {
      final r = Random(1018 + libelle.length);
      final formes = _formes[famille]!;
      final enClair = <String>[];
      for (var i = 0; i < 200; i++) {
        final valeur = formes[i % formes.length](r);
        final texte = '$libelle$valeur${_suites[i % _suites.length]}';
        final masque = await Ecluse.redact(texte);
        if (!_couvert(texte, valeur, masque)) enClair.add(texte);
        expect(Ecluse.restore(masque.maskedText, masque.mapping), texte);
      }
      expect(enClair.length, 0,
          reason: '${enClair.length}/200 en clair : ${enClair.take(3)}');
    });
  }

  test('témoins sans numéro : 5 % au plus masqués', () async {
    final masques = <String>[];
    for (final texte in _temoins) {
      final r = await Ecluse.redact(texte);
      if (r.entities.any((e) =>
          e.type == EntityType.pieceIdentite ||
          e.type == EntityType.identifiant)) {
        masques.add(texte);
      }
    }
    expect(masques.length, lessThanOrEqualTo(_temoins.length ~/ 20),
        reason: '$masques');
  });

  test('un NIR à clé fausse garde son type derrière le libellé long', () async {
    // NIR inventé, clé volontairement fausse.
    final r = await Ecluse.redact(
        'Numéro de sécurité sociale : 1 85 05 39 999 999 00');
    expect(r.entities.map((e) => e.type), [EntityType.nir]);
  });

  // Vu à la garde de couverture : le nombre ou le mot qui suit un NIR était
  // avalé par la valeur. NIR inventés, clés volontairement fausses ou justes.
  const apresUnNumero = <String, String>{
    'Numéro de sécurité sociale : 1 85 05 39 999 999 00 1250': '1250',
    'Numéro de sécurité sociale : 185053999999900 3 fois': '3',
    'numéro de sécurité sociale : 1.85.05.39.999.999.00 20': '20',
    'Numéro de sécurité sociale: 185o53999999900 noté': 'noté',
    'N° de sécurité sociale : 1\t85\t05\t39\t999\t999\t00 10': '10',
    'SSN 123-45-6789 3 enfants': '3',
    'passport number X12345678 42': '42',
  };
  for (final MapEntry(key: texte, value: suite) in apresUnNumero.entries) {
    test('ce qui suit reste lisible : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('] $suite'), reason: r.maskedText);
    });
  }

  test('l’étiquette reste lisible', () async {
    final r = await Ecluse.redact('passport number X1234567');
    expect(r.maskedText, 'passport number [PIECE_IDENTITE_1]');
  });
}
