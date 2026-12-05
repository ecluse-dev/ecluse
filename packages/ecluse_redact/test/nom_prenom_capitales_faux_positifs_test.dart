import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-379 : faux positifs de P2-377. Un mot en capitales du soin, un sigle, un
/// médicament ou un code à chiffres devant « , Prénom » n'est pas un
/// patronyme : il reste lisible, le prénom seul est masqué (sortie de `main`).
/// Les cas sont les témoins du 3e rapport de la sonde sur #677 (synthétiques).
///
/// Reprise après la sonde sur #684 : un mot de la liste qui est aussi un
/// patronyme du fichier INSEE (MAS, GARDE, CHAMBRE, TAXI, TA, ARS, HAS, FAM)
/// reste **masqué** (une fuite est pire qu'un sur-masquage). Les 33 régressions
/// du rapport sont des tests ci-dessous.
void main() {
  const motsDuSoin = [
    'CONVOCATION', 'PLANNING', 'ÉCHÉANCE', 'AGENDA', 'ABSENT', 'STAGIAIRE',
    'REMPLAÇANT', 'ÉTAGE', 'LIT', 'DIRECTION', 'SECRÉTARIAT', //
    'ASTREINTE', 'PHARMACIE', 'LABO', 'BIOLOGIE', 'TRANSPORT', //
    'AMBULANCE', //
    'COVID', 'CAF', 'CPAM', 'DOLIPRANE', //
    'AES', 'SAVS', 'IME', 'SESSAD', //
  ];

  for (final mot in motsDuSoin) {
    test('mot lisible : $mot, Marc', () async {
      final r = await Ecluse.redact('$mot, Marc doit rappeler la famille.');
      expect(r.maskedText, '$mot, [NOM_1] doit rappeler la famille.',
          reason: r.maskedText);
    });
  }

  // Les vrais patronymes restent masqués (cas positifs des trois rapports).
  const positifs = <String, String>{
    'VERDIER, Sophie est suivie par le Dr Lambert.': 'VERDIER',
    'VERDIER, Sophie est suivie. Mme VERDIER sortira.': 'VERDIER',
    'DUPRAT, Marc ce matin est calme.': 'DUPRAT',
    'LEFEBVRE, Marie sera revue lundi.': 'LEFEBVRE',
    'GIRARD, Thomas est calme.': 'GIRARD',
    'Vu BERTRAND, Pierre pour un bilan.': 'BERTRAND',
    'VAN DER BERG, Anna est suivie.': 'BERG',
    'MARTIN-DUPUIS, Julie est suivie.': 'MARTIN-DUPUIS',
    'ROUSSEAU, Camille est sortie.': 'ROUSSEAU',
  };
  for (final e in positifs.entries) {
    test('patronyme masqué : ${e.key}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, isNot(contains(e.value)), reason: r.maskedText);
    });
  }

  // Mots de la liste qui sont aussi des patronymes : masqués (sonde sur #684).
  const patronymesHomonymes = [
    'MAS', 'GARDE', 'CHAMBRE', 'TAXI', 'TA', 'ARS', 'HAS', 'FAM', //
    'MÂS', 'GARDÉ', 'ＭＡＳ', //
  ];
  for (final mot in patronymesHomonymes) {
    test('homonyme de patronyme masqué : $mot, Pierre', () async {
      final r =
          await Ecluse.redact('$mot, Pierre est suivi par le Dr Lambert.');
      expect(r.maskedText, startsWith('[NOM_1], [NOM_2] est suivi'),
          reason: r.maskedText);
    });
  }

  const regressionsDeLaSonde = <String, String>{
    'MAS, Pierre est suivi.\nTél. 06 12 34 56 78.':
        '[NOM_1], [NOM_2] est suivi.\nTél. [TELEPHONE_1].',
    'MAS, Pierre habite 12 rue des Lilas 25000 Besançon.':
        '[NOM_1], [NOM_2] habite [ADRESSE_1].',
    'GARDE, Hélène est arrivée à l\'EHPAD Les Tilleuls.':
        '[NOM_1], [NOM_2] est arrivée à l\'[ETABLISSEMENT_1].',
    'DU MAS, Pierre est suivi.': 'DU [NOM_1], [NOM_2] est suivi.',
    'MAS, Pierre et GIRARD, Thomas sont arrivés.':
        '[NOM_1], [NOM_2] et [NOM_3], [NOM_4] sont arrivés.',
    'GIRARD, Thomas et MAS, Pierre sont arrivés.':
        '[NOM_1], [NOM_2] et [NOM_3], [NOM_4] sont arrivés.',
    'Patient : MAS, Pierre né le 12/03/1950 est suivi.':
        'Patient : [NOM_1], [NOM_2] né le [DATE_NAISSANCE_1] est suivi.',
    'Contact : p.mas@exemple.fr\nMAS, Pierre est suivi.':
        'Contact : [EMAIL_1]\n[NOM_1], [NOM_2] est suivi.',
  };
  for (final e in regressionsDeLaSonde.entries) {
    test('patronyme voisin masqué : ${e.key.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, e.value, reason: r.maskedText);
    });
  }

  // 5e reprise : aucune exclusion ne repose sur un chiffre. Un mot à chiffre
  // devant « , Prénom » est masqué comme sur `main`, quel que soit son
  // contexte (mot de lieu, sigle). Cas des 2e, 3e et 4e rapports de la sonde
  // sur #684 (noms à chiffre glissé, noms courts, nom-tiret-numéro, codes).
  const patronymesAChiffre = [
    'DUP0NT', 'G1RARD', 'VERD1ER', 'MARTIN2', 'BRUN0', 'R0USSEAU', 'B0N', //
    'PET1T', 'MAS2', 'GARDE1', 'L1', 'LI2', 'LY1', 'NG1', 'MA2', 'H0', //
    'LE1', 'DA3', 'B0', 'L0', 'TA1', 'WU2', 'XU1', 'HA2', 'L00', 'L１', //
    'DUPONT-1', 'DUPONT\u20112', 'GIRARD\u20133', 'DUPONT-10', 'ROUX-2', //
    'MAS-2', 'GARDE-1', 'LE-2', 'LE-12', 'LY-3', //
    // Codes sans mot de lieu devant : masqués (sur-masquage sans fuite).
    'B12', 'A3', 'C204', 'H24', 'B7', 'T2A', 'SSR2', 'COVID19', //
    'COVID-19', 'SARS-COV-2', //
  ];
  for (final mot in patronymesAChiffre) {
    test('mot à chiffre sans mot de lieu masqué : $mot, Pierre', () async {
      final r =
          await Ecluse.redact('$mot, Pierre est suivi par le Dr Lambert.');
      expect(r.maskedText, startsWith('[NOM_1], [NOM_2] est suivi'),
          reason: r.maskedText);
    });
  }

  const voisinsDuMotAChiffre = <String, String>{
    'L1, Pierre habite 12 rue des Lilas 25000 Besançon.':
        '[NOM_1], [NOM_2] habite [ADRESSE_1].',
    'Tél. 06 12 34 56 78\nL1, Pierre est suivi.':
        'Tél. [TELEPHONE_1]\n[NOM_1], [NOM_2] est suivi.',
    'GIRARD, Thomas et L1, Pierre sont arrivés.':
        '[NOM_1], [NOM_2] et [NOM_3], [NOM_4] sont arrivés.',
    'MA2, Julie habite 12 rue des Lilas 25000 Besançon.':
        '[NOM_1], [NOM_2] habite [ADRESSE_1].',
    'LY2, Anne est suivie à l\'EHPAD Les Tilleuls, 25290 Ornans.':
        '[NOM_1], [NOM_2] est suivie à l\'[ETABLISSEMENT_1], [ADRESSE_1].',
    '1. DUPONT-1, Marie est suivie.\n2. DUPONT-2, Paul est suivi.':
        '1. [NOM_1], [NOM_2] est suivie.\n2. [NOM_3], [NOM_4] est suivi.',
    'DUP0NT, Marie habite 12 rue des Lilas 25000 Besançon. Tél. 06 12 34 56 78.':
        '[NOM_1], [NOM_2] habite [ADRESSE_1]. Tél. [TELEPHONE_1].',
    'Chambre B12, Marc DUPONT est admis.':
        'Chambre [NOM_1], [NOM_2] est admis.',
  };
  for (final e in voisinsDuMotAChiffre.entries) {
    test('mot à chiffre : voisins gardés : ${e.key.replaceAll('\n', '⏎')}',
        () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, e.value, reason: r.maskedText);
    });
  }

  // Accepté et noté dans LIMITES.md : un code de chambre devant « , Prénom »
  // est masqué comme un patronyme (sur-masquage, jamais une fuite). Le prénom
  // reste masqué aussi.
  const codesDeLieuMasques = <String, String>{
    'Chambre B12, Marc est admis.': 'Chambre [NOM_1], [NOM_2] est admis.',
    'Lit A3, Marc est admis.': 'Lit [NOM_1], [NOM_2] est admis.',
    'Salle C204, Marc attend.': 'Salle [NOM_1], [NOM_2] attend.',
    'Ch. B7, Marc attend.': 'Ch. [NOM_1], [NOM_2] attend.',
    'Box H24, Marc attend.': 'Box [NOM_1], [NOM_2] attend.',
    'COVID-19, Marc est isolé.': '[NOM_1], [NOM_2] est isolé.',
  };
  for (final e in codesDeLieuMasques.entries) {
    test('code de lieu masqué (sur-masquage accepté) : ${e.key}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, e.value, reason: r.maskedText);
    });
  }

  // 4e rapport de la sonde : 25 régressions « mot de lieu + patronyme à
  // chiffre » ; plus aucune ne doit laisser le mot à chiffre en clair.
  final apresMotDeLieu = <String, String>{
    'Dr Ch. DUP0NT, Marie est suivie.': 'DUP0NT',
    'Signé : Ch. G1RARD, Thomas est d\'accord.': 'G1RARD',
    'Vu au bureau G1RARD, Thomas pour un bilan.': 'G1RARD',
    'Transfert en chambre DUP0NT, Marie est installée.': 'DUP0NT',
    'Chambre DUP0NT, Marie est suivi.': 'DUP0NT',
    'chambre L1, Pierre est suivi.': 'L1',
    'CHAMBRE G1RARD, Thomas est suivi.': 'G1RARD',
    'Ch. LE1, Sophie est suivi.': 'LE1',
    'ch. MAS2, Pierre est suivi.': 'MAS2',
    'Ch L1, Pierre est suivi.': 'L1',
    'Lit B0, Jean est suivi.': 'B0',
    'lit DUPONT-1, Marie est suivi.': 'DUPONT-1',
    'Salle DUP0NT, Marie est suivi.': 'DUP0NT',
    'Box L1, Pierre est suivi.': 'L1',
    'Bureau G1RARD, Thomas est suivi.': 'G1RARD',
    'Pièce LE1, Sophie est suivi.': 'LE1',
    'Porte MAS2, Pierre est suivi.': 'MAS2',
    'Bât. B0, Jean est suivi.': 'B0',
    'Bat DUPONT-1, Marie est suivi.': 'DUPONT-1',
    'Étage L1, Pierre est suivi.': 'L1',
    'Chambre\u00a0DUP0NT, Marie est suivie.': 'DUP0NT',
    'Chambre\u202fL1, Pierre est suivi.': 'L1',
    'Chambre\tLE1, Sophie est suivie.': 'LE1',
    'Dossier comporte${' ' * 19}L1, Pierre est suivi.': 'L1',
    'Dossier comporte${'\t' * 19}DUP0NT, Marie est suivie.': 'DUP0NT',
  };
  for (final e in apresMotDeLieu.entries) {
    test(
        'patronyme à chiffre après un mot de lieu masqué : '
        '${e.key.replaceAll('\n', '⏎').replaceAll('\t', '⇥')}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, isNot(contains(e.value)), reason: r.maskedText);
    });
  }
}
