import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-487 (proposition de B, décision 93) : une espace insécable (U+00A0) ou
/// insécable fine (U+202F) après un mot-clé d'établissement qui n'est pas un
/// sigle (« Foyer⍽Les Tilleuls », « Clinique⍽Pasteur ») ne doit plus laisser le
/// nom en clair, SAUF dans un nom de voie (« 12 rue du Centre⍽Hospitalier »),
/// où l'adresse garde la main (sonde de #824, Q1 à Q10).
///
/// Chemin mesuré : `Ecluse.redact` puis `restore` (ce que reçoit le LLM).
/// Données synthétiques. Règle additive (décision 94) : le résultat final ne
/// démasque aucun caractère que le moteur seul masquait.
void main() {
  const nbsp = ' ';
  const fine = ' ';

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('hors voie : le nom est masqué', () {
    for (final sep in [nbsp, fine]) {
      for (final (texte, mot) in [
        ('Foyer${sep}Les Tilleuls, Paul Morel', 'Tilleuls'),
        ('Elle vit au Foyer${sep}Les Tilleuls depuis mars.', 'Tilleuls'),
        ('Clinique${sep}Pasteur, 3 place de l\'Église 70000 Vesoul', 'Pasteur'),
        ('Résidence${sep}Les Capucins à Vesoul', 'Capucins'),
        ('Maison de retraite${sep}Les Glycines', 'Glycines'),
      ]) {
        test(texte.replaceAll(sep, '⍽'), () async {
          final m = await masque(texte);
          expect(m, isNot(contains(mot)), reason: m);
          expect(m, contains('[ETABLISSEMENT_'), reason: m);
        });
      }
    }
  });

  group('Q1 à Q10 : dans une voie, la sortie reste celle de main', () {
    for (final sep in [nbsp, fine]) {
      for (final texte in [
        '12 rue du Centre${sep}Hospitalier',
        '12 rue de la Clinique${sep}Saint-Joseph',
        '7 rue du Centre$sepÉquestre',
        '3 avenue de la Clinique${sep}Pasteur',
        '5 impasse du Foyer${sep}Les Tilleuls',
        '8 chemin de la Résidence${sep}Les Capucins',
      ]) {
        test(texte.replaceAll(sep, '⍽'), () async {
          final m = await masque(texte);
          expect(m, isNot(contains('[ETABLISSEMENT_')), reason: m);
          expect(m, contains('[ADRESSE_1]'), reason: m);
        });
      }
    }
  });

  group('emplois génériques : jamais masqués', () {
    for (final texte in [
      'Le foyer${nbsp}fiscal est déclaré.',
      'La résidence${nbsp}principale est vendue.',
      'La clinique${nbsp}vétérinaire ferme.',
    ]) {
      test(texte.replaceAll(nbsp, '⍽'), () async {
        final m = await masque(texte);
        expect(m, isNot(contains('[ETABLISSEMENT_')), reason: m);
      });
    }
  });

  group('noms voisins : le nom de personne reste masqué', () {
    for (final texte in [
      'Mme Claire Martin, Foyer${nbsp}Les Tilleuls, Vesoul',
      'Foyer${nbsp}Les Tilleuls, M. Louis Perrin',
      'Paul Morel est accueilli au Foyer${nbsp}Les Tilleuls.',
      'Clinique${nbsp}Pasteur, Dr Paul Durand, 70000 Vesoul',
      'Mme Rose Lambert, Résidence${nbsp}Les Capucins',
    ]) {
      test(texte.replaceAll(nbsp, '⍽'), () async {
        final m = await masque(texte);
        for (final mot in [
          'Claire', 'Martin', 'Louis', 'Perrin', 'Morel', 'Durand', //
          'Lambert', 'Tilleuls', 'Pasteur', 'Capucins',
        ]) {
          expect(m, isNot(contains(mot)), reason: '$mot dans $m');
        }
        expect(m, contains('[NOM_'), reason: m);
      });
    }
  });

  group('additif : tout caractère masqué par le moteur seul reste masqué', () {
    // Le moteur seul (sans la lecture d'établissement ajoutée) : `detectors`
    // vide n'est pas disponible ; on compare à la sortie de la lecture de
    // `main`, EtablissementDetector() par défaut.
    for (final texte in [
      'Foyer${nbsp}Les Tilleuls, Paul Morel',
      '12 rue du Centre${nbsp}Hospitalier, Vesoul',
      'Mme Claire Martin, Clinique${nbsp}Pasteur',
      'Le foyer${nbsp}fiscal de Mme Rose Lambert',
    ]) {
      test(texte.replaceAll(nbsp, '⍽'), () async {
        final avant = const EtablissementDetector().detect(texte);
        final r = await Ecluse.redact(texte);
        final masques = List<bool>.filled(texte.length, false);
        for (final e in r.entities) {
          for (var i = e.start; i < e.end; i++) {
            masques[i] = true;
          }
        }
        for (final e in avant) {
          for (var i = e.start; i < e.end; i++) {
            expect(masques[i], isTrue, reason: 'position $i démasquée');
          }
        }
      });
    }
  });

  // Reprise 1/5 (sonde sur #854) : derrière l'insécable, un mot-clé exige un
  // nom propre d'établissement. Les quatre familles de faux positifs nouveaux
  // (qualificatifs, jours et mois, sigles, étiquettes) restent en clair
  // comme sur `main`.
  group('reprise 1/5 : sans nom propre, l\'emploi générique reste en clair',
      () {
    for (final texte in [
      // qualificatifs et mots d'usage
      'Il va au Centre${nbsp}Ville demain.',
      'Le Centre${nbsp}Commercial ouvre.',
      'Le Centre${nbsp}Hospitalier a appelé.',
      'La Résidence${nbsp}Principale est vendue.',
      'Le Foyer${nbsp}Fiscal est déclaré.',
      'La Clinique${nbsp}Vétérinaire ferme.',
      'Le Foyer${nbsp}Logement accueille vingt personnes.',
      'L\u2019Hôpital${nbsp}Public manque de lits.',
      'Le Centre${nbsp}Dentaire rappelle.',
      // jours et mois
      'Centre${nbsp}Lundi : atelier.',
      'Foyer${nbsp}Mardi matin, réunion.',
      'Clinique${nbsp}Septembre, rentrée.',
      'Résidence${nbsp}Juin, travaux.',
      // sigles
      'Centre${nbsp}MDPH, dossier reçu.',
      'Foyer${nbsp}CAF, attestation.',
      'Hôpital${nbsp}SAMU, appel.',
      // étiquettes
      'Centre${nbsp}Tél 03 84 75 12 34',
      'Foyer${nbsp}Adresse 12 rue Pasteur 70000 Vesoul',
      'Clinique${nbsp}Chambre 12',
      'Centre${nbsp}Service Pneumologie',
      // une civilité coupe le nom : la personne qui suit n'est pas un lieu
      'Le Foyer${nbsp}Fiscal de Mme Rose Lambert est déclaré.',
      'Le Centre${nbsp}Ville, M. Louis Perrin',
    ]) {
      test(texte.replaceAll(nbsp, '⍽').replaceAll(fine, '⍽ᶠ'), () async {
        final m = await masque(texte);
        expect(m, isNot(contains('[ETABLISSEMENT_')), reason: m);
      });
    }
  });

  group('reprise 1/5 : un nom propre derrière le mot-clé reste masqué', () {
    for (final (texte, mot) in [
      ('Centre${nbsp}Hospitalier Vesoul', 'Vesoul'),
      ('Centre${nbsp}Ville Haute', 'Haute'),
      ('Foyer${nbsp}Service Durand', 'Durand'),
      ('Clinique$nbsp« Les Tilleuls »', 'Tilleuls'),
      ('Résidence${nbsp}Mars, accueil', 'Mars'),
      ('Foyer${fine}Les Glycines', 'Glycines'),
    ]) {
      test(texte.replaceAll(nbsp, '⍽').replaceAll(fine, '⍽ᶠ'), () async {
        final m = await masque(texte);
        expect(m, isNot(contains(mot)), reason: m);
      });
    }
  });
}
