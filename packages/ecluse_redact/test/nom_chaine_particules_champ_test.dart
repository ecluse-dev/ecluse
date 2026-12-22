import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Libellé « Nom : » suivi d'une chaîne de particules en capitales et d'un
/// patronyme (P2-520). Sur `main`, « Nom : VAN DER BERG », « NOM : DE LA TOUR »
/// restaient entièrement en clair (« Nom » seul est ambigu : « Nom : Aspirine »
/// n'était retenu qu'au voisinage d'un « Prénom ») ; « Patient : VAN DEN
/// BROECK » était déjà masqué. Mesure de départ (`Ecluse.redact`) : les 24
/// phrases de `positifs`, 0 masquée.
///
/// Noms inventés ou génériques, aucune donnée réelle.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  // (libellé, valeur) : la valeur doit disparaître en entier.
  const positifs = <(String, String)>[
    ('Nom :', 'VAN DER BERG'),
    ('NOM :', 'DE LA TOUR'),
    ('Patient :', 'VAN DEN BROECK'),
    ('Nom :', 'DU BOIS'),
    ('Nom :', 'LE GALL'),
    ('NOM :', 'DES ORMEAUX'),
    ('Nom :', 'VON STEIN'),
    ('Nom :', 'DE LA ROCHE'),
    ('NOM :', 'DE FABRE'),
    ('Nom :', 'VAN DER LINDEN'),
    ('Nom :', 'LE ROUX'),
    ('Nom :', 'DE LA FONTAINE'),
    ('Nom :', 'DU PONT'),
    ('NOM :', 'DEL PIERO'),
    ('Nom :', 'DI MARCO'),
    ('Nom :', 'DE LA SALLE'),
    ('Nom :', 'VAN DEN HEUVEL'),
    ('NOM :', 'LE FORT'),
    ('Nom :', 'DA SILVA'),
    ('Nom :', 'DE VILLENEUVE'),
    ('Nom :', 'DU MOULIN'),
    ('NOM :', 'DES CHAMPS'),
    ('Nom :', 'TER HORST'),
    ('Résident :', 'VAN DER BERG'),
  ];

  group('la valeur est masquée en entier', () {
    for (final (etiquette, valeur) in positifs) {
      test('$etiquette $valeur', () async {
        final texte = '$etiquette $valeur';
        final sortie = await masque(texte);
        for (final mot in valeur.split(' ')) {
          expect(sortie, isNot(contains(mot)), reason: sortie);
        }
        expect(sortie, startsWith(etiquette));
      });
    }
    test('au milieu d\'une fiche', () async {
      final sortie = await masque('Fiche d\'accueil\nNom : VAN DER BERG\n'
          'Service : cardiologie\nMerci.');
      expect(sortie,
          'Fiche d\'accueil\nNom : [NOM_1]\nService : cardiologie\nMerci.');
    });
    test('espace insécable entre les mots', () async {
      final sortie = await masque('Nom : VAN DER BERG');
      expect(sortie, 'Nom : [NOM_1]');
    });
  });

  group('faux positifs : étiquettes suivies de mots d\'usage en capitales', () {
    // Famille 1 : étiquette ou libellé en capitales, sans particule en tête.
    const etiquettes = [
      'PRÉNOM',
      'ADRESSE',
      'SERVICE DE SOINS',
      'ADRESSE DU DOMICILE',
      'DATE DE NAISSANCE',
      'TÉLÉPHONE',
      'COURRIEL',
      'CHAMBRE 12',
      'MOTIF DE SORTIE',
      'TRANSFERT EN COURS',
      'SANS OBJET',
    ];
    // Famille 2 : particule + nom commun absent des fichiers INSEE.
    const nomsCommuns = [
      'DE LA SOCIÉTÉ',
      'DU PROJET',
      'DU CONTRAT',
      'DES SOINS',
      'DE L\'ÉTABLISSEMENT',
      'DE LA STRUCTURE',
      'DE L\'ENTREPRISE',
      'DE LA MUTUELLE',
      'DU CABINET',
      'DE LA DIRECTION',
      'DES RESSOURCES',
      'DE LA FAMILLE',
    ];
    for (final v in [...etiquettes, ...nomsCommuns]) {
      test('Nom : $v reste lisible', () async {
        final texte = 'Nom : $v';
        expect(await masque(texte), texte);
      });
    }
    test('minuscules : la règle ne lit pas', () async {
      expect(await masque('Nom : de la tour'), 'Nom : de la tour');
    });
    // Décision 247 (P2-899) : un « Nom : » seul sur sa ligne désigne une
    // personne ; ces trois formes restaient auparavant en clair.
    test('casse de titre ou un seul mot en capitales : masqué (P2-899)',
        () async {
      for (final t in ['Nom : Van der Berg', 'Nom : DUPONT']) {
        expect(await masque(t), 'Nom : [NOM_1]');
      }
    });
    test('médicament ou particule seule : reste lisible', () async {
      for (final t in ['Nom : ASPIRINE', 'NOM : DE']) {
        expect(await masque(t), t);
      }
    });
  });

  group('reprise (sonde de #894) : mots d\'usage et sigles après une particule',
      () {
    // Absents des fichiers INSEE (le test d'invariant plus bas le vérifie sur
    // toute la liste fermée) : « Nom : DU FICHIER » n'est pas un nom.
    const lisibles = [
      'DE LA PIÈCE',
      'DU FICHIER',
      'DE LA RUBRIQUE',
      'DU DOCUMENT',
      'DE LA LISTE',
      'DU GROUPE',
      'DES PARENTS',
      'DU RÉFÉRENT',
      'DU BÉNÉFICIAIRE',
      'DE LA PRESTATION',
      'DU REPAS',
      'DU RSA',
      'DE LA CNIL',
      'DU SAMU',
      'DU CCAS',
      'LE TUTEUR',
      'DU PRODUIT',
      'DES ENFANTS',
    ];
    for (final v in lisibles) {
      test('Nom : $v reste lisible', () async {
        final texte = 'Nom : $v';
        expect(await masque(texte), texte);
      });
    }
    // Sans particule en tête, la règle ne s'exerce pas : « main » fait déjà ce
    // qu'il fait (rien).
    for (final v in ['LUNDI', 'SERVICE', 'DEMANDE', 'MARS', 'FOYER', 'CHU']) {
      test('Nom : $v (sans particule) inchangé', () async {
        final texte = 'Nom : $v';
        expect(await masque(texte), texte);
      });
    }
    test('la donnée qui suit reste masquée', () async {
      final sortie = await masque('Nom : DU PORTABLE 07 12 34 56 78');
      expect(sortie, isNot(contains('07 12 34 56 78')));
    });
    test('un vrai nom reste masqué à côté d\'un mot d\'usage', () async {
      final sortie = await masque('Nom : DU FICHIER\nNom : VAN DER BERG');
      expect(sortie, isNot(contains('BERG')));
    });
  });

  group('invariant : une donnée voisine ne passe jamais en clair', () {
    final cas = <(String, List<String>)>[
      ('Nom : VAN DER BERG Prénom : Claire', ['BERG', 'Claire']),
      ('Nom : DE LA TOUR\nPrénom : Paul\nNé le 03/04/1950', ['TOUR', 'Paul']),
      ('Nom : VAN DER BERG, tél 06 12 34 56 78', ['BERG', '06 12 34 56 78']),
      (
        'Nom : DU BOIS Adresse : 12 rue des Lilas, 70000 Vesoul',
        ['BOIS', 'Lilas']
      ),
      (
        'Nom : DE LA ROCHE courriel claire.roche@exemple.invalid',
        ['ROCHE', 'claire.roche@exemple.invalid']
      ),
      ('Mme Claire Dupont\nNom : LE GALL\nPrénom : Anne', ['Dupont', 'GALL']),
      ('Nom : VAN DEN HEUVEL Foyer Les Tilleuls', ['HEUVEL', 'Tilleuls']),
    ];
    for (final (texte, donnees) in cas) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final d in donnees) {
          expect(sortie, isNot(contains(d)), reason: sortie);
        }
      });
    }
  });

  group('critère INSEE : aucun nom commun de la liste n\'est un nom', () {
    test('liste contre patronymes et prénoms du dépôt', () {
      String plie(String s) {
        const de = 'àâäéèêëîïôöùûüç';
        const vers = 'aaaeeeeiioouuuc';
        final b = StringBuffer();
        for (final c in s.toLowerCase().split('')) {
          final i = de.indexOf(c);
          b.write(i >= 0 ? vers[i] : c);
        }
        return b.toString();
      }

      final insee = <String>{};
      for (final f in [
        'patronymes_effectifs.tsv.gz',
        'first_names_effectifs.tsv.gz'
      ]) {
        final lignes = const LineSplitter().convert(utf8.decode(gzip
            .decode(File('../ecluse_reference/assets/$f').readAsBytesSync())));
        for (final l in lignes) {
          if (l.isEmpty || l.startsWith('#')) continue;
          insee.add(plie(l.split('\t').first));
        }
      }
      expect(insee.length, greaterThan(100000));
      final fautifs = NameDetector.nomsCommunsDeLibellePourTest
          .where(insee.contains)
          .toList()
        ..sort();
      expect(fautifs, isEmpty);
    });
  });

  group('limite : un nom commun présent à l\'INSEE reste masqué', () {
    for (final v in ['DE LA COMMUNE', 'DU DOMICILE', 'DE LA VILLE']) {
      test('Nom : $v', () async {
        final sortie = await masque('Nom : $v');
        expect(sortie, 'Nom : [NOM_1]');
      });
    }
  });
}
