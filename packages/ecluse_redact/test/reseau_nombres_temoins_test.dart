/// P2-1030 (décision 274) : des nombres qui ne sont ni une adresse IP ni des
/// coordonnées. Toutes les valeurs sont synthétiques.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  const d = IdentifiantDetector();

  List<String> reseau(String texte) => [
        for (final e in d.detect(texte))
          if (e.type == EntityType.reseau) texte.substring(e.start, e.end),
      ];

  group('restent lisibles', () {
    for (final texte in [
      'Dosages : 2.5000, 5.0000',
      'Taux 1.0856, 1.2745',
      'Cours EUR/USD 1,0856 / 1,0921',
      'Poids 12,5000 ; 13,2500',
      'pH 7,3521 | 7,4012',
      'Pièce 25.0000 / 30.0000 mm',
      'Coefficients 1.4142; 1.7321',
      'Lot 1 : 45.12000, 45.13000 g',
      'Perfusion 12.50000, 13.25000 ml.',
      'La version du logiciel est 4.19.0.27',
      'La version actuelle est la 4.19.0.27',
      'Critères 10.11.12.13 et 10.11.12.14',
      'version=10.11.12.13',
      'Version="10.11.12.13"',
      'Version : « 10.11.12.13 »',
      'Numéro de version : « 10.11.12.13 »',
      'Chrome 131.0.67.85',
      'Rubrique 12.10.14.11',
      'Le critère 10.11.12.13 est rempli',
      'Exigence 11.3.12.10',
      'Item 10.2.31.4 du référentiel',
      'Pilote 27.21.14.7 installé',
      'Mise à niveau 11.2.153.12 disponible',
      'Logiciel en 4.19.0.27 depuis hier',
      'Fichier a1::b2',
      'clé ab::12',
      'std::vec1 et Add::add1',
    ]) {
      test(texte, () => expect(reseau(texte), isEmpty));
    }
  });

  group('restent masqués', () {
    for (final (texte, attendus) in [
      ('Relevé 47.23781, 6.02413 ce matin.', ['47.23781, 6.02413']),
      ('GPS 47.2378, 6.0241', ['47.2378, 6.0241']),
      ('Elle habite au 47.2378, 6.0241.', ['47.2378, 6.0241']),
      ('Il réside en 47.2378, 6.0241.', ['47.2378, 6.0241']),
      ('Coordonnées du domicile : 47.2378, 6.0241', ['47.2378, 6.0241']),
      ('Position :\n47.2378, 6.0241', ['47.2378, 6.0241']),
      ('Lieu de vie 47,2378 ; 6,0241', ['47,2378 ; 6,0241']),
      ('Sur la carte : 47.2378, 6.0241', ['47.2378, 6.0241']),
      ('Latitude et longitude 47.2378, 6.0241', ['47.2378, 6.0241']),
      ('Poste fe80::1ff:fe23 isolé.', ['fe80::1ff:fe23']),
      ('IP fe80::1 à vérifier.', ['fe80::1']),
      ('Adresse IPv6 : 2001:db8::', ['2001:db8::']),
      // Un nouvel annonceur ne libère jamais une plage privée.
      ('Pilote 192.168.14.27', ['192.168.14.27']),
      ('Logiciel 172.16.4.9', ['172.16.4.9']),
      // Ni à travers un autre mot.
      ('Le logiciel appelle 82.64.113.209.', ['82.64.113.209']),
      ('Le pilote habite au 82.64.113.209.', ['82.64.113.209']),
    ]) {
      test(texte, () => expect(reseau(texte), attendus));
    }
  });
}
