import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/src/heuristics/adresse_detector.dart';
import 'package:test/test.dart';

/// P2-1016 : adresses étrangères (données synthétiques, graine fixe).
const _detecteur = AdresseDetector();

String _masque(String texte) {
  final sortie = StringBuffer();
  var i = 0;
  for (final e in resolveOverlaps(_detecteur.detect(texte))) {
    sortie
      ..write(texte.substring(i, e.start))
      ..write('§');
    i = e.end;
  }
  sortie.write(texte.substring(i));
  return sortie.toString();
}

const _racines = [
  'Quorv', 'Malvau', 'Renske', 'Ringst', 'Maud', 'Julian', 'Verdan',
  'Belmor', //
];

void main() {
  final alea = Random(1016);
  T tire<T>(List<T> l) => l[alea.nextInt(l.length)];
  String nom() => tire(_racines);
  int numero() => 1 + alea.nextInt(980);

  /// Voies étrangères, avec ou sans type de voie connu.
  final avecType = <String Function()>[
    () => '${numero()} ${nom()}dreef',
    () => '${nom()}stigen ${numero()}',
    () => '${nom()}gatan ${numero()}',
    () => '${nom()}laan ${numero()}',
    () => '${numero()} ${nom()} Street',
    () => '${numero()} ${nom()} Road',
    () => 'Via ${nom()}, ${numero()}',
    () => 'Calle ${nom()} ${numero()}',
    () => '${nom()}strasse ${numero()}',
    () => '${numero()} Contrada ${nom()}',
  ];
  final sansType = <String Function()>[
    () => '${numero()} ${nom()}holm',
    () => '${nom()}bakken ${numero()}',
  ];
  final queues = <String Function()>[
    () => '',
    () => ', Apt. ${numero()}',
    () => ', ${10000 + alea.nextInt(89999)} ${nom()}a',
    () => ', ${nom()}ese',
    () => ', ${nom()}ton, Sweden',
  ];

  String resteEnClair(String texte, String adresse) {
    final masque = _masque(texte);
    // Aucun morceau de l'adresse (mots de trois lettres et nombres) lisible.
    final morceaux =
        RegExp(r'[A-Za-z]{3,}|\d+').allMatches(adresse).map((m) => m.group(0)!);
    final libelle = texte.substring(0, texte.indexOf(adresse));
    final suite =
        masque.startsWith(libelle) ? masque.substring(libelle.length) : masque;
    return morceaux.any(suite.contains) ? masque : '';
  }

  for (final libelle in [
    'Adresse : ',
    'ADRESSE : ',
    'Adresse du domicile : ',
    'Address: ',
    '"street_address": "',
    '<street_address>',
    'demeurant ',
    'domicilié au ',
    'situé au ',
    'domicile situé à ',
  ]) {
    test('0 / 200 en clair derrière « $libelle »', () {
      var clairs = 0;
      for (var i = 0; i < 200; i++) {
        final adresse =
            '${tire([...avecType, ...sansType])()}${tire(queues)()}';
        if (resteEnClair('$libelle$adresse', adresse).isNotEmpty) clairs++;
      }
      expect(clairs, 0);
    });
  }

  test('sans libellé : 20 / 200 au plus en clair', () {
    var clairs = 0;
    for (var i = 0; i < 200; i++) {
      final adresse = '${tire(avecType)()}${tire(queues)()}';
      if (resteEnClair('Courrier à envoyer au $adresse', adresse).isNotEmpty) {
        clairs++;
      }
    }
    expect(clairs, lessThanOrEqualTo(20));
  });

  test('restent lisibles', () {
    for (final texte in [
      'Adresse : à compléter',
      'Adresse postale',
      'Adresse postale : à préciser',
      'Adresse : voir annexe 3',
      'Adresse : Voir annexe 3',
      'Adresse : Annexe 3',
      'Adresse : Bâtiment 2',
      'Adresse : 3 Mars 2026',
      'Adresse mail : à renseigner',
      'Adresse IP : 10.0.0.1',
      'Le service est situé au 2 Étage.',
      'Adresse : inchangée depuis 12 ans',
      'Nous avons reçu 12 personnes via le portail 3 fois.',
      'La Regata 12 est annulée.',
      'Le 3 Way Handshake est décrit.',
      'Déposé sur 2 Google Drive partagés.',
      'Voir 4 Time Square.',
      'Atelier 2 Open Way prévu.',
    ]) {
      expect(_masque(texte), texte, reason: texte);
    }
  });

  test('le pays derrière une adresse masquée l\'est aussi', () {
    expect(_masque('12 rue de la Gare, 75001 Paris, France.'), '§, §.');
    expect(_masque('Écrire au 75001 Paris - Belgique'), 'Écrire au § - §');
    // Un nom d'organisme n'est pas un pays.
    expect(_masque('70000 Vesoul, France Travail vous reçoit.'),
        '§, France Travail vous reçoit.');
  });

  test('la phrase qui suit reste lisible', () {
    expect(_masque('Adresse : 75 Grangatan. Le patient va bien.'),
        'Adresse : §. Le patient va bien.');
    expect(_masque('demeurant 271 Contrada Verdi, est reçu ce jour.'),
        'demeurant §, est reçu ce jour.');
    expect(
        _masque('Adresse : 12 Quorv Street M. Untel'), 'Adresse : § M. Untel');
  });

  test('coût linéaire', () {
    for (final motif in [
      'Adresse : 1 ',
      '1 Aa ',
      'Via Aa ',
      'Adresse : Aa Aa ',
      '1 Quorv Street, Aa, ',
    ]) {
      final texte = motif * (60000 ~/ motif.length);
      final montre = Stopwatch()..start();
      _detecteur.detect(texte);
      expect(montre.elapsed, lessThan(const Duration(seconds: 20)),
          reason: motif);
    }
  });
}
