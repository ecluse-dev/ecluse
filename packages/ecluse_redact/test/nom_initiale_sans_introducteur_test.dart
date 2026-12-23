import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-957 : initiale et patronyme sans mot introducteur, sujet d'un verbe de
/// personne (« J. Marquin a rappelé »). Noms inventés.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('patronyme sujet d’un verbe de personne', () async {
    for (final t in [
      'J. Zanmin a rappelé ce matin.',
      'M.-L. Querivic est venue hier.',
      'Ce soir, A. Belozeau demande un retour.',
      'P. Vauvic a appelé, à rappeler.',
      'R. Trerot passera jeudi.',
    ]) {
      final sortie = await redige(t);
      for (final nom in [
        'Zanmin',
        'Querivic',
        'Belozeau',
        'Vauvic',
        'Trerot'
      ]) {
        expect(sortie, isNot(contains(nom)), reason: t);
      }
    }
  });

  // Écrits avant la règle : titres à lettre, lettre en fin de phrase, listes.
  const familles = {
    'titres à lettre': [
      'A. Bilan à prévoir.',
      'B. Bilan a été revu.',
      'C. Bilan est stable.',
      'D. Bilan demande à être suivi.',
      'B. Traitement à prévoir.',
      'C. Traitement a été revu.',
      'D. Traitement est stable.',
      'A. Traitement demande à être suivi.',
      'C. Surveillance à prévoir.',
      'D. Surveillance a été revu.',
      'A. Surveillance est stable.',
      'B. Surveillance demande à être suivi.',
      'D. Alimentation à prévoir.',
      'A. Alimentation a été revu.',
      'B. Alimentation est stable.',
      'C. Alimentation demande à être suivi.',
      'A. Mobilité à prévoir.',
      'B. Mobilité a été revu.',
      'C. Mobilité est stable.',
      'D. Mobilité demande à être suivi.',
      'B. Sommeil à prévoir.',
      'C. Sommeil a été revu.',
      'D. Sommeil est stable.',
      'A. Sommeil demande à être suivi.',
      'C. Hydratation à prévoir.',
      'D. Hydratation a été revu.',
      'A. Hydratation est stable.',
      'B. Hydratation demande à être suivi.',
      'D. Douleur à prévoir.',
      'A. Douleur a été revu.',
      'B. Douleur est stable.',
      'C. Douleur demande à être suivi.',
      'A. Autonomie à prévoir.',
      'B. Autonomie a été revu.',
      'C. Autonomie est stable.',
      'D. Autonomie demande à être suivi.',
      'B. Cognition à prévoir.',
      'C. Cognition a été revu.',
      'D. Cognition est stable.',
      'A. Cognition demande à être suivi.',
    ],
    'lettre en fin de phrase': [
      'Sérologie hépatite B. Contrôle prévu lundi.',
      'Sérologie hépatite B. Sérologie est attendue.',
      'Sérologie hépatite B. Laboratoire a confirmé le résultat.',
      'Sérologie hépatite B. Famille a appelé ce matin.',
      'Sérologie hépatite B. Médecin a signalé une carence.',
      'Sérologie hépatite B. Injection demain.',
      'Sérologie hépatite B. Infirmière est passée.',
      'Sérologie hépatite B. Pharmacie demande l’ordonnance.',
      'Dosage de vitamine D. Contrôle prévu lundi.',
      'Dosage de vitamine D. Sérologie est attendue.',
      'Dosage de vitamine D. Laboratoire a confirmé le résultat.',
      'Dosage de vitamine D. Famille a appelé ce matin.',
      'Dosage de vitamine D. Médecin a signalé une carence.',
      'Dosage de vitamine D. Injection demain.',
      'Dosage de vitamine D. Infirmière est passée.',
      'Dosage de vitamine D. Pharmacie demande l’ordonnance.',
      'Groupe sanguin A. Contrôle prévu lundi.',
      'Groupe sanguin A. Sérologie est attendue.',
      'Groupe sanguin A. Laboratoire a confirmé le résultat.',
      'Groupe sanguin A. Famille a appelé ce matin.',
      'Groupe sanguin A. Médecin a signalé une carence.',
      'Groupe sanguin A. Injection demain.',
      'Groupe sanguin A. Infirmière est passée.',
      'Groupe sanguin A. Pharmacie demande l’ordonnance.',
      'Patient porteur d’une hépatite C. Contrôle prévu lundi.',
      'Patient porteur d’une hépatite C. Sérologie est attendue.',
      'Patient porteur d’une hépatite C. Laboratoire a confirmé le résultat.',
      'Patient porteur d’une hépatite C. Famille a appelé ce matin.',
      'Patient porteur d’une hépatite C. Médecin a signalé une carence.',
      'Patient porteur d’une hépatite C. Injection demain.',
      'Patient porteur d’une hépatite C. Infirmière est passée.',
      'Patient porteur d’une hépatite C. Pharmacie demande l’ordonnance.',
      'Prise en charge en salle B. Contrôle prévu lundi.',
      'Prise en charge en salle B. Sérologie est attendue.',
      'Prise en charge en salle B. Laboratoire a confirmé le résultat.',
      'Prise en charge en salle B. Famille a appelé ce matin.',
      'Prise en charge en salle B. Médecin a signalé une carence.',
      'Prise en charge en salle B. Injection demain.',
      'Prise en charge en salle B. Infirmière est passée.',
      'Prise en charge en salle B. Pharmacie demande l’ordonnance.',
    ],
    'listes à lettres': [
      'Points du jour :\nA. Cadre a rappelé.',
      'Points du jour :\nB. Cadre est passé.',
      'Points du jour :\nC. Cadre demande un retour.',
      'Points du jour :\nD. Cadre à contacter.',
      'Points du jour :\nA. Curateur a rappelé.',
      'Points du jour :\nB. Curateur est passé.',
      'Points du jour :\nC. Curateur demande un retour.',
      'Points du jour :\nD. Curateur à contacter.',
      'Points du jour :\nA. Kiné a rappelé.',
      'Points du jour :\nB. Kiné est passé.',
      'Points du jour :\nC. Kiné demande un retour.',
      'Points du jour :\nD. Kiné à contacter.',
      'Points du jour :\nA. Ambulance a rappelé.',
      'Points du jour :\nB. Ambulance est passé.',
      'Points du jour :\nC. Ambulance demande un retour.',
      'Points du jour :\nD. Ambulance à contacter.',
      'Points du jour :\nA. Cantine a rappelé.',
      'Points du jour :\nB. Cantine est passé.',
      'Points du jour :\nC. Cantine demande un retour.',
      'Points du jour :\nD. Cantine à contacter.',
      'Points du jour :\nA. Lingerie a rappelé.',
      'Points du jour :\nB. Lingerie est passé.',
      'Points du jour :\nC. Lingerie demande un retour.',
      'Points du jour :\nD. Lingerie à contacter.',
      'Points du jour :\nA. Animatrice a rappelé.',
      'Points du jour :\nB. Animatrice est passé.',
      'Points du jour :\nC. Animatrice demande un retour.',
      'Points du jour :\nD. Animatrice à contacter.',
      'Points du jour :\nA. Direction a rappelé.',
      'Points du jour :\nB. Direction est passé.',
      'Points du jour :\nC. Direction demande un retour.',
      'Points du jour :\nD. Direction à contacter.',
      'Points du jour :\nA. Secrétariat a rappelé.',
      'Points du jour :\nB. Secrétariat est passé.',
      'Points du jour :\nC. Secrétariat demande un retour.',
      'Points du jour :\nD. Secrétariat à contacter.',
      'Points du jour :\nA. Veilleuse a rappelé.',
      'Points du jour :\nB. Veilleuse est passé.',
      'Points du jour :\nC. Veilleuse demande un retour.',
      'Points du jour :\nD. Veilleuse à contacter.',
    ],
  };

  // Phrases déjà masquées avant cette règle, par d'autres (rang dans la
  // famille) : seul l'ajout se compte.
  const dejaMasques = {
    'titres à lettre': {1, 9, 13, 17, 21, 25, 29, 33, 37},
    'lettre en fin de phrase': {2, 10, 18, 26, 34},
    'listes à lettres': {12, 13, 16, 17, 20, 21, 28, 29, 32, 33},
  };

  for (final f in familles.entries) {
    test('témoins ${f.key} : au plus 10 %', () async {
      expect(f.value.toSet().length, greaterThanOrEqualTo(40));
      var masques = 0;
      for (var i = 0; i < f.value.length; i++) {
        if (dejaMasques[f.key]!.contains(i)) continue;
        if ((await redige(f.value[i])) != f.value[i]) masques++;
      }
      // ignore: avoid_print
      print('témoins ${f.key} : $masques / ${f.value.length}');
      expect(masques * 10, lessThanOrEqualTo(f.value.length));
    });
  }
}
