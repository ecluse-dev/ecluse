import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-379 : faux positifs de P2-377. Un mot en capitales du soin, un sigle, un
/// médicament ou un code à chiffres devant « , Prénom » n'est pas un
/// patronyme : il reste lisible, le prénom seul est masqué (sortie de `main`).
/// Les cas sont les témoins du 3e rapport de la sonde sur #677 (synthétiques).
void main() {
  const motsDuSoin = [
    'CONVOCATION', 'PLANNING', 'ÉCHÉANCE', 'AGENDA', 'ABSENT', 'STAGIAIRE',
    'REMPLAÇANT', 'ÉTAGE', 'CHAMBRE', 'LIT', 'DIRECTION', 'SECRÉTARIAT', //
    'ASTREINTE', 'GARDE', 'PHARMACIE', 'LABO', 'BIOLOGIE', 'TRANSPORT', //
    'AMBULANCE', 'TAXI', //
    'COVID', 'COVID-19', 'TA', 'CAF', 'CPAM', 'ARS', 'HAS', 'DOLIPRANE', //
    'AES', 'SAVS', 'FAM', 'MAS', 'IME', 'SESSAD', //
    'B12', 'A3', 'C204', //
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
}
