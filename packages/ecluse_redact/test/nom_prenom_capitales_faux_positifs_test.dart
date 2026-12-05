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
    'COVID', 'COVID-19', 'CAF', 'CPAM', 'DOLIPRANE', //
    'AES', 'SAVS', 'IME', 'SESSAD', //
    'B12', 'A3', 'C204', 'H24', 'B7', //
  ];

  for (final mot in motsDuSoin) {
    test('mot lisible : $mot, Marc', () async {
      final r = await Ecluse.redact('$mot, Marc doit rappeler la famille.');
      expect(r.maskedText, '$mot, [NOM_1] doit rappeler la famille.',
          reason: r.maskedText);
    });
  }

  const codes = <String, String>{
    'Chambre B12, Marc est admis.': 'Chambre B12, [NOM_1] est admis.',
    'Lit A3, Marc est admis.': 'Lit A3, [NOM_1] est admis.',
    'Salle C204, Marc attend.': 'Salle C204, [NOM_1] attend.',
  };
  for (final e in codes.entries) {
    test('code à chiffres lisible : ${e.key}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, e.value, reason: r.maskedText);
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

  // 3e reprise : un mot de type nom avec un chiffre glissé (saisie, OCR, numéro
  // accolé) reste un patronyme possible : masqué. Seule la forme d'un code
  // (lettre(s) puis chiffres, sigle-chiffres, plus de chiffres que de lettres)
  // est écartée (B12, A3, C204, COVID-19 ci-dessus).
  const patronymesAChiffre = [
    'DUP0NT', 'G1RARD', 'VERD1ER', 'MARTIN2', 'BRUN0', 'R0USSEAU', 'B0N', //
    'PET1T', 'MAS2', 'GARDE1', //
  ];
  for (final mot in patronymesAChiffre) {
    test('patronyme à chiffre masqué : $mot, Pierre', () async {
      final r =
          await Ecluse.redact('$mot, Pierre est suivi par le Dr Lambert.');
      expect(r.maskedText, startsWith('[NOM_1], [NOM_2] est suivi'),
          reason: r.maskedText);
    });
  }

  test('patronyme à chiffre : le voisin reste masqué', () async {
    final r = await Ecluse.redact(
        'DUP0NT, Marie habite 12 rue des Lilas 25000 Besançon. Tél. 06 12 34 56 78.');
    expect(r.maskedText,
        '[NOM_1], [NOM_2] habite [ADRESSE_1]. Tél. [TELEPHONE_1].',
        reason: r.maskedText);
  });
}
