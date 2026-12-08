import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-439 (décision 77, partie 2 du redécoupage de P2-427) : un sigle de
/// structure (« MAS », « FAM », « ESAT »…) porté comme patronyme derrière une
/// civilité et un prénom (« Mme Claire MAS ») est un patronyme : sur `main`, la
/// civilité retient « Claire » et laisse « MAS » en clair, parce que le sigle
/// est un mot-clé d'établissement. Une seule règle : prénom connu + sigle en
/// capitales qui n'ouvre aucun nom d'établissement. Les témoins du bas fixent
/// ce qui ne bouge pas (établissements, sigles de structure, décision 59).
/// Textes synthétiques. Chemin mesuré : `Ecluse.redact`, puis `restore`.
void main() {
  // (texte, mots qui ne doivent plus apparaître dans le texte masqué)
  const fuites = <(String, List<String>)>[
    ('Mme Claire MAS est venue.', ['MAS', 'Claire']),
    ('Mme Hélène MAS est venu.', ['MAS', 'Hélène']),
    ('Mme Claire FAM est venue.', ['FAM', 'Claire']),
    ('M. Paul MAS est venu.', ['MAS', 'Paul']),
    ('Madame Nadia MAS, née en 1950, est venue.', ['MAS', 'Nadia']),
    ('Mme Claire MAS', ['MAS', 'Claire']),
    ('Mme Claire MAS\nest venue.', ['MAS', 'Claire']),
    ('Mme Claire MAS.', ['MAS', 'Claire']),
    ('Mme Claire MAS 12 rue des Lilas 70000 Vesoul', ['MAS', 'Claire']),
    // Titre professionnel : seul le nom est masqué, le titre reste.
    ('Dr Bastien MAS est venu. MAS, Bastien est suivi.', ['MAS', 'Bastien']),
    // Un patronyme reconnu reste retenu pour ses mentions suivantes.
    ('Mme Claire MAS est venue. Mme MAS est partie.', ['MAS', 'Claire']),
    ('Mme Claire MAS est venue. MAS est partie.', ['MAS']),
    ('Mme Claire MAS est venue. Mme Mas est revenue.', ['MAS', 'Mas']),
    ('Mme Claire DE MAS est venue. Mme De Mas est revenue.', ['MAS', 'Mas']),
    // Mention seconde : le prénom puis le sigle, séparés.
    ('Mme Claire MAS est venue. Claire a été revue.', ['Claire', 'MAS']),
  ];

  for (final (texte, mots) in fuites) {
    test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final m in mots) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
      // Invariant 3 : restauration exacte, valeurs aux positions d'origine.
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      for (final e in r.entities) {
        expect(texte.substring(e.start, e.end), e.value);
      }
    });
  }

  // Reprise 1 (sonde #777) : un sigle suivi d'un nom d'établissement que la
  // garde ne connaissait pas (« au », « aux », « en », « sur », guillemets)
  // laissait en clair la civilité et le prénom, ou la fin de l'établissement.
  // (texte, mots qui ne doivent pas rester en clair)
  const suitesNonGardees = <(String, List<String>)>[
    ('Mme Claire MAS « Les Tilleuls »', ['Claire', 'Mme', 'Tilleuls']),
    ('Mme Claire MAS "Les Tilleuls"', ['Claire', 'Mme', 'Tilleuls']),
    ('Mme Claire MAS \u201cLes Tilleuls\u201d', ['Claire', 'Mme', 'Tilleuls']),
    ('M. Paul ESAT au Bois Joli', ['Paul', 'Bois', 'Joli']),
    ('Mme Claire MAS au Bois Joli est fermée.', ['Claire', 'Bois', 'Joli']),
    ('Dr Paul IME « Les Tilleuls »', ['Paul', 'Tilleuls']),
    ('Madame Anne EHPAD aux Quatre Vents', ['Anne', 'Quatre', 'Vents']),
    ('M. Paul CHU en Ville', ['Paul', 'Ville']),
    ('Mme Claire CHS « La Roche »', ['Claire', 'Roche']),
    ('Mlle Nadia CH en Haute-Saône', ['Nadia', 'Haute']),
    ('Mme Claire MAS sur Ognon', ['Claire', 'Ognon', 'sur']),
    ('Mme Claire FAM en Seille', ['Claire', 'Seille']),
    ('Mme Hélène ITEP au Village', ['Hélène', 'Village']),
    ('Mme Claire MAS\tsur Ognon', ['Claire', 'Ognon']),
    ('Mme Claire MAS sur Ognon\n12 rue des Lilas', ['Claire', 'Ognon']),
    (
      'Rendez-vous avec Mme Claire MAS au Bois Joli demain.',
      ['Claire', 'Bois']
    ),
    ('Mme Claire MAS au Bois Joli. Mme Mas rappelle.', ['Claire', 'Bois']),
  ];

  for (final (texte, mots) in suitesNonGardees) {
    test('suite d\'établissement : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final m in mots) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Filet (décision du pilote) : même sans la garde, si le nom produit par la
  // règle du sigle chevauche un établissement détecté sur le même texte, la
  // règle ne s'applique pas et la sortie est celle de `main`. On désactive la
  // garde pour prouver le filet seul, de bout en bout.
  const suitesFilet = <String>[
    'Mme Claire MAS sur Ognon',
    'Mme Claire MAS « Les Tilleuls »',
    'M. Paul ESAT au Bois Joli',
    'Mme Claire MAS Les Tilleuls',
    'Rendez-vous avec Mme Claire FAM en Seille demain.',
  ];
  for (final texte in suitesFilet) {
    test('filet sans garde : $texte', () async {
      NameDetector.gardeSuiteActive = false;
      try {
        final r = await Ecluse.redact(texte);
        for (final m in [
          'Claire',
          'Paul',
          'Mme',
          'Ognon',
          'Tilleuls',
          'Seille'
        ]) {
          expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
        }
        expect(r.maskedText, contains('[ETABLISSEMENT_1]'));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      } finally {
        NameDetector.gardeSuiteActive = true;
      }
    });
  }

  // « CH » est aussi « chemin » : `AdresseDetector` lit « CH en congé⏎70000
  // Vesoul » comme une adresse qui chevauche le nom allongé ; sur `main` le nom
  // « Mme Hélène » était masqué. Le filet laisse la sortie de `main`.
  for (final texte in [
    '12 rue des Lilas\nMme Hélène CH en congé\n70000 Vesoul',
    '12 rue des Lilas\nM. Paul CH sur rendez-vous\n70000 Vesoul',
    '12 rue des Lilas\nMme Hélène CH zz Tilleuls\n70000 Vesoul',
  ]) {
    test('filet, adresse voisine : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final m in ['Hélène', 'Paul', 'Mme']) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Reprise 2 (sonde #777, 2e passage) : une adresse ou un établissement peut
  // finir sur la CIVILITÉ (« 12 rue du M » dans « 12 rue du M. Paul MAS »,
  // « Clinique M »). Sur `main` cette entité gagne et le nom reste en clair ;
  // le nom allongé jusqu'au sigle gagnait à son tour et le DÉBUT de l'adresse
  // ou de l'établissement passait en clair. Le filet regarde l'empan complet
  // (civilité + prénom + sigle). (texte, mots masqués sur `main` qui doivent
  // le rester)
  const debutsAvantCivilite = <(String, List<String>)>[
    ('12 rue du M. Paul MAS', ['12', 'rue']),
    ('12 rue du M. Paul MAS 70000 Vesoul', ['12', 'rue', '70000']),
    ('3 place M. Paul MAS, 70000 Vesoul', ['place', '70000']),
    ('12 avenue Mme. Paul MAS', ['12', 'avenue']),
    ('12 impasse M. Claire MAS', ['12', 'impasse']),
    ('12, rue du Mme. Claire MAS', ['12', 'rue']),
    (
      'Mme Lucie MAS habite 12 rue du M. Paul MAS 70000 Vesoul',
      ['Lucie', '12', 'rue', '70000']
    ),
    (
      'Résidence M. Paul MAS, 12 rue des Lilas, 70000 Vesoul',
      ['Résidence', '12', 'rue']
    ),
    ('Clinique M. Paul MAS', ['Clinique']),
    ('12 cours M. Paul MAS', ['12', 'cours']),
    ('12 chemin Mme. Paul FAM', ['12', 'chemin']),
    ('12 Rue Du M. Paul MAS', ['12', 'Rue']),
    ('12 allée du M. Paul ESAT', ['12', 'allée']),
    ('12 rue M. Paul MAS', ['12', 'rue']),
    ('Hôpital M. Paul MAS', ['Hôpital']),
    ('Centre M. Paul MAS', ['Centre']),
  ];

  for (final (texte, mots) in debutsAvantCivilite) {
    test('entité finissant sur la civilité : $texte', () async {
      final r = await Ecluse.redact(texte);
      for (final m in mots) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Le filet ne retire rien au gain : sans établissement, le sigle reste le
  // patronyme, garde active ou non.
  test('filet : sans établissement détecté, le sigle est retenu', () async {
    for (final active in [true, false]) {
      NameDetector.gardeSuiteActive = active;
      try {
        final r = await Ecluse.redact('Mme Claire MAS zz Tilleuls');
        expect(r.maskedText, isNot(contains('MAS')), reason: r.maskedText);
        expect(r.maskedText, isNot(contains('Claire')), reason: r.maskedText);
      } finally {
        NameDetector.gardeSuiteActive = true;
      }
    }
  });

  // (texte, extraits qui doivent rester lisibles). Verts sur `main`, écrits
  // avant la correction pour fixer le voisinage.
  const temoins = <(String, List<String>)>[
    (
      'Structures : ESAT, Foyer, MAS, SAVS à contacter.',
      ['ESAT, Foyer, MAS, SAVS']
    ),
    ('Le patient est suivi à la MAS, ESAT, Foyer.', ['MAS, ESAT, Foyer']),
    ('Mme Claire MAS dépend de la MAS Pierre angulaire.', ['angulaire']),
    // Suites que `EtablissementDetector` ne reconnaît pas non plus : sortie de
    // `main` conservée (le sigle reste en clair, rien ne se perd).
    ('Mme Claire MAS sous Bois', ['MAS sous Bois']),
    ('Mme Claire MAS lès Vesoul', ['MAS lès Vesoul']),
    ('Mme Claire MAS d\'Ognon', ['MAS d\'Ognon']),
    ('Mme Claire MAS l\u2019Étang', ['MAS l\u2019Étang']),
    (
      'Mme Claire MAS \u2018Les Tilleuls\u2019',
      ['MAS \u2018Les Tilleuls\u2019']
    ),
    ('Mme Claire MAS des Tilleuls', ['[ETABLISSEMENT_1]']),
    ('Mme Claire MAS de la Roche', ['de la Roche']),
    ('Mme Claire MAS Les Tilleuls', ['[ETABLISSEMENT_1]']),
    ('Mme Claire MAS Pierre angulaire accueille.', ['[ETABLISSEMENT_1]']),
    ('Mme Claire, MAS Pierre angulaire accueille.', ['[ETABLISSEMENT_1]']),
    (
      'Claire MAS est venue. Elle dépend de la MAS des Tilleuls.',
      ['[ETABLISSEMENT_1]']
    ),
    (
      'Mme Claire est venue. Elle dépend de la MAS Les Tilleuls.',
      ['[ETABLISSEMENT_1]']
    ),
    ('Le patient est suivi à la MAS Les Tilleuls.', ['[ETABLISSEMENT_1]']),
    (
      'Claire MAS est venue. Structures : ESAT, Foyer, MAS, SAVS à contacter.',
      ['SAVS à contacter']
    ),
    ('Claire MAS est venue. MAS, ESAT et Foyer fermeront.', ['ESAT et Foyer']),
    // Un sigle sans prénom devant n'est jamais un patronyme.
    ('Mme MAS est partie.', ['est partie']),
    ('Elle est suivie par la MAS depuis mars.', ['la MAS depuis mars']),
    ('Le dossier va à la MAS puis à la FAM.', ['à la FAM']),
  ];

  for (final (texte, gardes) in temoins) {
    test('témoin inchangé : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final g in gardes) {
        expect(r.maskedText, contains(g), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}
