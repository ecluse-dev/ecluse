/// P2-1132 (décision 303) : « Mme Brelard… Brelard-Quorvaux », le nom doublé
/// sans lettre étrangère sortait en clair. Phrases et noms inventés.
///
/// Les témoins ont été écrits avant la règle.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const etablis = [
  'Brelard', 'Quorvaux', 'Kelbrun', 'Drouvier', 'Vautrelle', //
  'Salvignon', 'Treboux', 'Charvolin', 'Perruchot', 'Morvandier', //
];

const autres = [
  'Zavrillec', 'Malorvin', 'Tarvenic', 'Braveld', 'Kervadec', //
  'Pellorce', 'Grimaudet', 'Lussigny', 'Fauconnet', 'Mirabaud', //
];

final doubles = [
  for (final etabli in etablis)
    for (final autre in autres) ...[
      (etabli, '$etabli-$autre'),
      (etabli, '$autre-$etabli'),
    ],
];

/// Un patronyme établi, suivi ou précédé de ce qui ne désigne personne.
const courants = ['Brelard', 'Petit', 'Blanc', 'Roche', 'Grand'];
const composes = [
  '{}-Père', '{}-Mardi', '{}-EHPAD', '{}-Dossier', '{}-Planning', //
  '{}-Urgent', '{}-Chambre', '{}-Visite', '{}-Matin', '{}-Famille', //
  '{}-Traitement', '{}-Bilan', '{}-Janvier', '{}-Accueil', '{}-Nuit', //
  'Mont-{}', 'Pont-{}', 'Val-{}', 'Port-{}', 'Saint-{}', //
  'Service-{}', 'Dossier-{}', 'Retour-{}', 'Unité-{}', 'Secteur-{}', //
  '{}-Retour', '{}-Sortie', '{}-Entrée', '{}-Repas', '{}-Soins', //
  '{}-Toilette', '{}-Kiné', '{}-Appel', '{}-Courrier', '{}-Rappel', //
  '{}-Voir', '{}-Merci', '{}-Bonjour', '{}-Lundi', '{}-Vendredi', //
];
final temoins = [
  for (final nom in courants)
    for (final forme in composes) (nom, forme.replaceFirst('{}', nom)),
];

Future<String> masque(String t, [Dossier? d]) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

void main() {
  test('200 noms doublés français : 20 en clair au plus', () async {
    final seuls = <String>[];
    final suivantes = <String>[];
    for (final (etabli, double) in doubles) {
      final autre = double.split('-').firstWhere((p) => p != etabli);
      final d = Dossier();
      final premier = await masque('Mme $etabli est là. $double rappelle.', d);
      if (premier.contains(etabli) || premier.contains(autre)) {
        seuls.add(double);
      }
      final second = await masque('$double rappellera.', d);
      if (second.contains(etabli) || second.contains(autre)) {
        suivantes.add(double);
      }
    }
    expect(doubles.length, 200);
    expect(seuls.length, lessThanOrEqualTo(20), reason: '$seuls');
    expect(suivantes.length, lessThanOrEqualTo(20), reason: '$suivantes');
  });

  test('200 témoins : le composé reste lisible', () async {
    final masques = <String>[];
    for (final (nom, compose) in temoins) {
      final texte = await masque('Mme $nom est là. Voir $compose demain.');
      if (!texte.contains(compose)) masques.add(compose);
    }
    expect(temoins.length, 200);
    expect(masques.length, lessThanOrEqualTo(10), reason: '$masques');
  });

  test('un titre ou une civilité collés ne sont pas un second nom', () async {
    for (final colle in ['Prof', 'Dr', 'Docteur', 'Mme', 'Monsieur']) {
      final texte = await masque('Mme Brelard est là. Voir Brelard-$colle.');
      expect(texte, contains('-$colle'), reason: texte);
    }
  });
}
