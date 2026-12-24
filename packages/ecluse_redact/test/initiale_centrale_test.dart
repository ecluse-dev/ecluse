/// P2-1040 (décision 278) : « Prénom I. Nom » dont aucun mot n'est forcément
/// dans une liste. Phrases et noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  Future<String> masque(String t, [Dossier? d]) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  for (final (texte, nom) in [
    ('Vu Margit G. Åkesson lundi.', 'Åkesson'),
    ('Compte rendu : Dobroslav T. van Holubek, présent.', 'Holubek'),
    ('Compte rendu : Radomir P. Wróblicz, présent.', 'Wróblicz'),
    ('Contacter Chidi S. Adebisi demain.', 'Adebisi'),
    ('Kenji L. Brumel-Quorvaux est là.', 'Quorvaux'),
  ]) {
    test('masqué : $texte', () async {
      expect(await masque(texte), isNot(contains(nom)));
    });
  }

  test('le patronyme reste masqué dans la pièce suivante', () async {
    final d = Dossier();
    await masque('Vu Margit G. Åkesson lundi.', d);
    expect(await masque('Åkesson rappellera demain.', d),
        isNot(contains('Åkesson')));
  });

  test('un nom sûr recouvert par un empan plus long reste appris', () async {
    final d = Dossier();
    await masque('197 Saint-Claude R. Allard', d);
    expect(await masque('Vu Allard lundi.', d), isNot(contains('Allard')));
  });

  test('la règle n’enjambe pas une tabulation', () async {
    expect(await masque('Claude\tK. Brumel'), endsWith('Brumel'));
  });

  test('une civilité « M. » devant un prénom n’est pas une initiale', () async {
    expect(await masque('Saint-Claude M. Lucie Blanc.'),
        startsWith('Saint-Claude'));
  });

  for (final texte in [
    'Annexe B. Protocole de nettoyage.',
    'Voir Salle A. Bâtiment principal.',
    'Zone C. Couloir des consultations.',
    'Vu Annexe B. Protocole.',
    'Appeler Pharmacie V. Compte rendu à diffuser.',
    'Tome C. Recueil des délibérations.',
  ]) {
    test('reste lisible : $texte', () async {
      expect(await masque(texte), texte);
    });
  }
}
