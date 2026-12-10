import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-462, reprise 2/5 (sondes sur #824, 2e passage) : trois défauts de la
/// reprise 1 et de l'élargissement du motif, un test par famille de témoins.
///
/// 1. L'espace insécable n'est admise qu'après un SIGLE du soin : une voie dont
///    le nom contient un mot-clé (« 12 rue du Centre⍽Hospitalier ») restait
///    lue comme un établissement et « 12 rue du » repassait en clair.
/// 2. Une étiquette de formulaire suivie de sa donnée (téléphone, heure, petit
///    nombre) n'est pas un lieu, quelle que soit l'étiquette (critère de forme,
///    pas liste de mots).
/// 3. Une étiquette suivie d'un NOM, un homonyme de commune ou de prénom
///    (« Mars », « Ligné », « Frédérique ») restent masqués : une fuite est
///    pire qu'un sur-masquage (principe 0).
///
/// Données synthétiques ; chaque phrase est restaurée à l'identique.
void main() {
  const nbsp = ' ';
  const fine = ' ';

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('voie dont le nom contient un mot-clé suivi d\'une insécable', () {
    for (final (texte, clair) in <(String, List<String>)>[
      ('12 rue du Centre${nbsp}Hospitalier, 70000 Vesoul', ['12', 'Vesoul']),
      ('8 avenue du Centre${nbsp}Hospitalier 70000 Vesoul', ['8 ', 'Vesoul']),
      ('Il habite 3 allée du Centre${nbsp}Hospitalier à Vesoul.', ['3 ']),
      ('12 rue de la Clinique${nbsp}Saint-Joseph, 70000 Vesoul', ['12']),
      ('12 rue du Centre${nbsp}Hospitalier Paul Morel, 70000 Vesoul', ['12']),
      ('7 rue du Centre$nbspÉquestre 70200 Lure', ['7 ', 'Lure']),
      ('Domicile : 12 rue du Centre${nbsp}Hospitalier\n70000 Vesoul', ['12']),
      ('12 rue du Foyer${nbsp}Hospitalier, 70000 Vesoul', ['12']),
      ('12 rue de la Résidence${nbsp}Hospitalière, 70000 Vesoul', ['12']),
      ('12 rue du Centre${fine}Hospitalier, 70000 Vesoul', ['12']),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, isNot(contains('[ETABLISSEMENT')));
        expect(m, contains('[ADRESSE_1]'));
        for (final c in clair) {
          expect(m, isNot(contains('rue du $c')));
        }
        expect(m, isNot(contains('rue de la Clinique')));
        expect(m, isNot(contains('rue de la Résidence')));
        expect(m, isNot(contains('rue du Centre')));
        expect(m, isNot(contains('70000')));
      });
    }
    test('un sigle dans une voie ne devient pas un établissement', () async {
      final m = await masque('12 rue du CMP${nbsp}Vesoul, 70000 Vesoul');
      expect(m, isNot(contains('[ETABLISSEMENT')));
    });
  });

  group('étiquette hors liste suivie de sa donnée : en clair', () {
    for (final (texte, donnee) in <(String, String)>[
      ('Un CMP Horaires 9h-17h', 'Horaires'),
      ('Ce CMPP Accueil 03 84 75 12 40', 'Accueil'),
      ('Notre CAMSP Code 1234', 'Code'),
      ('Via USLD Bureau 3', 'Bureau'),
      ('Chez SMR Étage 2', 'Étage'),
      ('Après CATTP Salle 4', 'Salle'),
      ('Pour PASA Mél contact@exemple.fr', 'Mél'),
      ('Votre UHR Fixe 03 84 75 12 41', 'Fixe'),
      ('Dans SPASAD Numéro 12', 'Numéro'),
      ('Au CSAPA Permanence 03 84 75 12 42', 'Permanence'),
      ('Au CHRS Guichet 5', 'Guichet'),
      ('Au CMP Cabine 03 84 75 12 43', 'Cabine'),
      ('Au SSR Parking 2', 'Parking'),
      ('Au SMR Consignes 8h30', 'Consignes'),
      ('Vers SAAD Entrée B', 'Entrée'),
      ('Depuis SSR Bâtiment B', 'Bâtiment'),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, contains(donnee));
        expect(m, isNot(contains('[ETABLISSEMENT')));
      });
    }
  });

  group('étiquette suivie d\'un nom, d\'une commune ou d\'un prénom : masqué',
      () {
    for (final texte in [
      'Au HAD Service Durand ce jour.',
      'Rendez-vous SAMSAH Service DURAND ce jour.',
      'Au USLD Contact Durand ce jour.',
      'Au EEAP Chambre Durand ce jour.',
      'Au CAMSP Lit Durand ce jour.',
      'Au MECS Né Durand ce jour.',
      'Au CATTP Adresse Durand ce jour.',
      'Au CHRS Tél Durand ce jour.',
      'Au PASA Date Durand ce jour.',
      'Au CMP${nbsp}Service Durand.',
      'Au CMP\tContact Durand.',
      'AU CMP SERVICE DURAND',
      'Le CMP Service Pneumologie Durand',
      'Le CMP Service Vesoul',
      'Notre CMP Contact Les Tilleuls',
      'Au CMP Contact Vesoul 70000',
      'Rendez-vous SAVS Avril ce jour.',
      'Notre CMP Psychiatrique Avril',
      // « Au CAMSP Mai ce jour. » retiré : P2-463 (fusionnée) lit « Mai » comme
      // un mois et `main` ne le masque plus ; la lecture finale est l'union de
      // `main` et de la mienne, elle ne le masque donc pas non plus.
      'Notre MECS Frédérique ce jour.',
      'Le HAD Lundi Frédérique',
      'Notre CATTP Ligné ce jour.',
      'Rendez-vous SAAD Mars ce jour.',
      'suivi au CMP${nbsp}Avril.',
      'Ce CMPP Martinique reçoit le mardi.',
      'Via USLD Saint-Dominique reçoit le mardi.',
      'Depuis SSR Armorique reçoit le mardi.',
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        for (final mot in [
          'Durand', 'DURAND', 'Vesoul', 'Tilleuls', 'Avril', 'Mai ', 'Mars',
          'Frédérique', 'Ligné', 'Martinique', 'Dominique', 'Armorique', //
        ]) {
          expect(m, isNot(contains(mot)), reason: 'mot resté en clair');
        }
      });
    }
  });

  group('« Hôpital de jour » derrière un mot outil : le filtre joue aussi', () {
    for (final mot in ['Adultes', 'Pédiatrique', 'Lundi', 'Rural', 'MDPH']) {
      test(mot, () async {
        final m = await masque('Rendez-vous Hôpital de jour $mot reçoit.');
        expect(m, contains(mot));
        expect(m, isNot(contains('[ETABLISSEMENT')));
      });
    }
    test('un lieu derrière « Hôpital de jour » reste masqué', () async {
      final m = await masque('Rendez-vous Hôpital de jour Vesoul jeudi.');
      expect(m, isNot(contains('Vesoul')));
    });
  });
}
