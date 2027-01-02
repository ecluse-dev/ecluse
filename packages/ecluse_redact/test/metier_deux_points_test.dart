import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Métier ou fonction, deux-points, un mot seul à capitale (P2-1867) :
/// « Kiné : Zelgof » sortait en clair, alors que « Curateur : M. Zelgof » est
/// masqué. Noms inventés, tirage à graine fixe.
const _metiers = [
  'Kiné', 'Kinésithérapeute', 'IDE', 'IDEC', 'ASH', 'AS', 'AES', 'AMP', //
  'AS de nuit', 'IDE de jour', 'Ergo', 'Ergothérapeute', 'Orthophoniste',
  'Psychomotricienne', 'Diététicienne', 'Psychologue', 'Psychiatre', 'Psy',
  'Médecin', 'Médecin traitant', 'Pharmacien', 'Infirmier', 'Infirmière',
  'Infirmière référente', 'Aide-soignante', 'Auxiliaire de vie',
  'Cadre de santé', 'Éducateur', 'Éducatrice', 'Assistante sociale',
  'Animatrice', 'Moniteur', 'Mandataire',
  'Mandataire judiciaire', 'Curateur', 'Curatrice',
  'Avocat', 'Notaire', 'Juge', 'Secrétaire', 'Directrice',
];

/// Pièges publiés : jours, mois, états, actes, lieux. Écrits avant le code.
const _pieges = [
  'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche',
  'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Demain', 'Matin', //
  // États.
  'Absente', 'Absent', 'Présent', 'Disponible', 'Indisponible', 'Remplacée',
  'Vacant', 'Aucun', 'Aucune', 'Néant', 'Inconnu', 'Nouveau', 'Nouvelle',
  'Arrêt', 'Congés', 'Vacances', 'Repos', 'Formation', 'Grève', 'Maladie',
  'Prévenu', 'Informé', 'Contacté', 'Injoignable', 'Oui', 'Non', 'Néante',
  'Changement', 'Intérim', 'Libre', 'Occupée', 'Retraitée',
  // Actes.
  'Respiratoire', 'Marche', 'Transferts', 'Mobilisation', 'Rééducation',
  'Verticalisation', 'Massage', 'Bilan', 'Pansement', 'Toilette', 'Douche',
  'Prise', 'Glycémie', 'Injection', 'Perfusion', 'Surveillance', 'Évaluation',
  'Kinésithérapie', 'Orthophonie', 'Déglutition', 'Équilibre', 'Escaliers',
  'Aérosol', 'Distribution', 'Visite', 'Entretien', 'Synthèse', 'Courrier',
  // Lieux.
  'Accueil', 'Bureau', 'Salle', 'Étage', 'Pavillon', 'Aile', 'Unité',
  'Cuisine', 'Lingerie', 'Réfectoire', 'Jardin', 'Chambre', 'Couloir',
  'Infirmerie', 'Pharmacie', 'Secrétariat', 'Domicile', 'Hôpital', 'Clinique',
  'Cabinet', 'Besançon', 'Dole', 'Vesoul', 'Belfort', 'Montbéliard', 'Lons',
];

List<String> _noms(int n) {
  final h = Random(1867);
  const debuts = ['Zel', 'Vor', 'Ker', 'Brin', 'Quor', 'Dra', 'Mel', 'Tal'];
  const milieux = ['go', 'vel', 'za', 'bri', 'nou', 'ka', 'do', 'lu'];
  const fins = ['f', 'c', 'la', 'nec', 'vat', 'din', 'rat', 'quet', 'eau'];
  String un(List<String> l) => l[h.nextInt(l.length)];
  final noms = <String>{};
  while (noms.length < n) {
    noms.add('${un(debuts)}${un(milieux)}${un(fins)}');
  }
  return noms.toList();
}

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  test('0 nom en clair sur 200 tirages, métier par métier', () async {
    final noms = _noms(200);
    final restes = <String, int>{};
    for (final metier in _metiers) {
      var enClair = 0;
      for (final nom in noms) {
        if ((await _masque('$metier : $nom')).contains(nom)) enClair++;
      }
      if (enClair > 0) restes[metier] = enClair;
    }
    expect(restes, isEmpty);
  });

  test('les trois formes de la fiche, et leurs voisines', () async {
    for (final (texte, attendu) in const [
      ('Kiné : Zelgof', 'Kiné : [NOM_1]'),
      (
        'AS de nuit : Zelgof, IDE : Kervella',
        'AS de nuit : [NOM_1], IDE : [NOM_2]'
      ),
      ('Mandataire : Zelgof', 'Mandataire : [NOM_1]'),
      ('Kiné: Zelgof.', 'Kiné: [NOM_1].'),
      ('Curateur : Le Zelgof (à rappeler)', 'Curateur : [NOM_1] (à rappeler)'),
      ('IDE : Zelgof / AS : Kervella', 'IDE : [NOM_1] / AS : [NOM_2]'),
    ]) {
      expect(await _masque(texte), attendu, reason: texte);
    }
  });

  test('un seul mot : deux mots ou une phrase ne sont pas lus ici', () async {
    for (final texte in const [
      'Kiné : Marche avec canne',
      'IDE : Surveiller la plaie',
      'Kiné : Lundi',
      'IDE : Absente',
      'Kiné : Respiratoire',
      'Mandataire : Inconnu',
      'Mandataire : Néant',
      // Signalés ou laissés par d'autres choix (P2-1403, P2-1119).
      'Référent : Zelgof',
      'Tuteur : Zelgof',
    ]) {
      expect(await _masque(texte), texte);
    }
  });

  test('au plus 10 % des 100 pièges publiés sont masqués', () async {
    final masques = <String>[];
    for (final mot in _pieges) {
      for (final metier in const ['Kiné', 'IDE', 'Mandataire']) {
        final texte = '$metier : $mot';
        if (await _masque(texte) != texte) {
          masques.add(mot);
          break;
        }
      }
    }
    expect(_pieges.length, greaterThanOrEqualTo(100));
    expect(masques.length, lessThanOrEqualTo(_pieges.length ~/ 10),
        reason: masques.join(' '));
  });
}
