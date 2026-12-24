/// P2-1012 (décision 271) : adresses IPv4 sans libellé, IPv6, coordonnées GPS.
/// Toutes les valeurs sont synthétiques (plages de documentation ou tirées au
/// hasard).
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

  group('IPv4 sans libellé', () {
    for (final (texte, attendu) in [
      ('Le poste 192.168.14.27 ne répond plus.', '192.168.14.27'),
      ('http://10.20.30.40/admin', '10.20.30.40'),
      ('hôte:10.20.30.40:8080', '10.20.30.40'),
      ('{"host":"172.16.4.9"}', '172.16.4.9'),
      ('(serveur 203.0.113.55)', '203.0.113.55'),
      ('Réseau 192.168.10.0/24.', '192.168.10.0'),
      ('Connexion depuis 198.51.100.7.', '198.51.100.7'),
      // Un mot qui commence comme un annonceur n'en est pas un.
      ('Connexion vers 198.51.100.7 refusée.', '198.51.100.7'),
      ('Accès via 198.51.100.7.', '198.51.100.7'),
      ('Camille Verneuil depuis 198.51.100.7.', '198.51.100.7'),
      ('Le pointeur cible 198.51.100.7.', '198.51.100.7'),
      ('La version 2 du portail tourne sur 192.168.1.20.', '192.168.1.20'),
    ]) {
      test(texte, () => expect(reseau(texte), [attendu]));
    }
  });

  group('IPv4 : témoins lisibles', () {
    for (final texte in [
      'Mise à jour vers la version 4.19.0.27 faite.',
      'Correctif v4.19.0.27 installé.',
      'Version du logiciel : 4.19.0.27.',
      'Passage des versions 4.19.0.27 et 4.20.1.13 à la suivante.',
      'Voir le chapitre 4.12.3.10 du guide.',
      'Article 12.4.1.10 du règlement.',
      'Voir § 3.10.2.14 de la procédure.',
      'Point 1.2.3.4 de l’ordre du jour.',
      'Référence 300.168.14.27 à vérifier.',
      'Numéro 1.192.168.14.27 du classement.',
      // Morceaux de codes abîmés par l'OCR (relevés par le banc).
      'Suivi du colis 0o.93.79.66.0o.33 en cours.',
      'Commande oO.28.27.42.25.I7.90 expédiée.',
      'Bon n° 1O.03.57.97.2I.79.85.52 à rapprocher.',
      'Lot 5I.28.35.99.9 reçu.',
      'Identifiant machine 92.44.32.95.o à saisir.',
      'Lot 76.7o.O7.46.2l.59.16.01.12 reçu.',
    ]) {
      test(texte, () => expect(reseau(texte), isEmpty));
    }
  });

  group('IPv6', () {
    for (final (texte, attendu) in [
      (
        'Interface 2001:0db8:85a3:0000:0000:8a2e:0370:7334 active.',
        '2001:0db8:85a3:0000:0000:8a2e:0370:7334'
      ),
      ('Ping vers fe80::1ff:fe23:4567:890a.', 'fe80::1ff:fe23:4567:890a'),
      ('http://[2001:db8::7]:8080/', '2001:db8::7'),
      ('adresse:2001:db8:4::', '2001:db8:4::'),
      ('(2001:db8::42:1)', '2001:db8::42:1'),
      ('"ip6":"fd12:3456:789a::1"', 'fd12:3456:789a::1'),
      ('IPv6:2001:db8::9/64', '2001:db8::9'),
      ('Source ::ffff:192.0.2.128 journalisée.', '::ffff:192.0.2.128'),
    ]) {
      test(texte, () => expect(reseau(texte), [attendu]));
    }
  });

  group('IPv6 : témoins lisibles', () {
    for (final texte in [
      'Appel à 12:30:45 puis 14:05:10.',
      'Carte 3c:22:fb:9a:10:7e remplacée.',
      'Empreinte 9f:86:d0:81:88:4c:7d:65:9a:2f:ea:a0:c5:5a:d0:15 connue.',
      'Fonction std::vector et Foo::bar.',
      'Rapport 2:1 :: voir la suite.',
      'Commit 9f86d081884c7d659a2feaa0c55ad015a3bf4f1b.',
    ]) {
      test(texte, () => expect(reseau(texte), isEmpty));
    }
  });

  group('coordonnées GPS', () {
    for (final (texte, attendus) in [
      ('47,23781,6,02413', ['47,23781,6,02413']),
      ('Domicile : 47.2378, 6.0241.', ['47.2378, 6.0241']),
      ('(47.23781,6.02413)', ['47.23781,6.02413']),
      ('geo:47.2378;6.0241', ['47.2378;6.0241']),
      ('Point -12.34567 / -45.67891 relevé.', ['-12.34567 / -45.67891']),
      ('Relevé 47,23781 ; 6,02413 ce matin.', ['47,23781 ; 6,02413']),
      ('47.2378° N, 6.0241° E', ['47.2378° N, 6.0241° E']),
      ('N 47.2378 E 6.0241', ['N 47.2378 E 6.0241']),
      ('{"lat":47.2378,"lng":6.0241}', ['47.2378', '6.0241']),
      ('latitude: 47.2378 / longitude: 6.0241', ['47.2378', '6.0241']),
    ]) {
      test(texte, () => expect(reseau(texte), attendus));
    }
  });

  group('coordonnées : témoins lisibles', () {
    for (final texte in [
      'Dosages 0.0025, 0.0031 mg.',
      'Valeurs 147.2378, 6.0241 hors bornes.',
      'Montants 47.23, 6.02.',
      'Cours 1.0856 puis 1.1234 hier.',
      'Indices 1234.5678, 2345.6789.',
      // P2-1030 : quatre décimales sans libellé de lieu.
      'Point -12.3456 / -45.6789 relevé.',
      'Relevé 47,2378 ; 6,0241 ce matin.',
    ]) {
      test(texte, () => expect(reseau(texte), isEmpty));
    }
  });

  test('Ecluse.redact masque et restaure', () async {
    const texte = 'Poste 192.168.14.27, domicile 47.2378, 6.0241.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('192.168')));
    expect(r.maskedText, isNot(contains('47.2378')));
    expect(r.maskedText, isNot(contains('6.0241')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}
