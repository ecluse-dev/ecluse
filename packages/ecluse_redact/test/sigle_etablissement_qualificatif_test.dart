import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// P2-463 : un sigle du soin (P2-454) suivi seulement d'un jour, d'un mois ou
/// d'un qualificatif (« au CMP Lundi », « du SAMSAH Renforcé ») était masqué
/// comme établissement ; avant #813 aucun de ces sigles n'était masqué (sonde sur
/// #813 : 30 faux positifs). Les sigles suivis d'un nom restent masqués.
/// Données synthétiques ; chemin mesuré : `Ecluse.redact` puis `restore`.
void main() {
  Future<void> lisible(String texte, String mot) async {
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, contains(mot), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  Future<void> masque(String texte, String mot) async {
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains(mot)), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  group('sigle + jour, mois ou qualificatif : lisible', () {
    for (final (texte, mot) in const [
      ('Rendez-vous au CMP Lundi à 14 h.', 'CMP Lundi'),
      ('Rendez-vous au SAVS Mercredi à 14 h.', 'SAVS Mercredi'),
      ('Contact : HAD Dimanche prochain.', 'HAD Dimanche'),
      ('Rendez-vous au CMP Janvier à 14 h.', 'CMP Janvier'),
      ('Appel du SAMSAH Renforcé ce matin.', 'SAMSAH Renforcé'),
      ('Appel du SAVS Mobile ce matin.', 'SAVS Mobile'),
      ('Appel du CMPP Enfants ce matin.', 'CMPP Enfants'),
      ('Appel du CATTP Thérapeutique ce matin.', 'CATTP Thérapeutique'),
      ('Appel du SSR Gériatrique ce matin.', 'SSR Gériatrique'),
      ('Appel du SAAD Spécialisée ce matin.', 'SAAD Spécialisée'),
      ('Appel du PASA Polyvalent ce matin.', 'PASA Polyvalent'),
      ('Appel du SAVS Mobile Renforcé ce matin.', 'SAVS Mobile Renforcé'),
    ]) {
      test(texte, () => lisible(texte, mot));
    }
  });

  group('sigle + nom : toujours masqué (gains de P2-454)', () {
    for (final (texte, mot) in const [
      ('Rendez-vous au CMP Vesoul à 14 h.', 'Vesoul'),
      ('Rendez-vous au SAVS Les Tilleuls à 14 h.', 'Tilleuls'),
      ('Appel du SAMSAH Saint-Jean ce matin.', 'Saint-Jean'),
      ('Appel du HAD Besançon ce matin.', 'Besançon'),
      ('Appel du SAVS Nord ce matin.', 'Nord'),
      ('Appel du SAVS Lundi Vesoul ce matin.', 'Vesoul'),
      ('Appel du SAVS Les Tilleuls Lundi ce matin.', 'Tilleuls'),
      ('Appel du CMP Mobile Les Tilleuls ce matin.', 'Tilleuls'),
    ]) {
      test(texte, () => masque(texte, mot));
    }
  });

  group('mois homonyme d\'une commune : le lieu reste masqué (sonde #828)', () {
    for (final (texte, mot) in const [
      ('Il est suivi au SSR Mars.', 'Mars'),
      ('Il est suivi au CMP Mars (07320).', 'Mars'),
      ('Il est suivi au CMP Avril.', 'Avril'),
      ('Il est suivi au CMP Avril (54200).', 'Avril'),
      ('Il est suivi au CMP Mars 07320 depuis mai.', 'Mars'),
      ('Adresse : CMP Avril, 54200 Avril.', 'Avril'),
    ]) {
      test(texte, () => masque(texte, mot));
    }
    test('les autres mois restent lisibles', () async {
      await lisible('Rendez-vous au CMP Juin à 14 h.', 'CMP Juin');
      await lisible('Rendez-vous au CMP Mai à 14 h.', 'CMP Mai');
    });
  });

  test('voisin : un nom de personne à côté reste masqué', () async {
    for (final (texte, nom) in const [
      ('Claire Martin au CMP Lundi à 14 h.', 'Martin'),
      ('Rendez-vous au CMP Lundi pour Claire Martin.', 'Martin'),
      ('Appel du SAVS Mobile pour Mme Julie Verneluot.', 'Verneluot'),
    ]) {
      await masque(texte, nom);
    }
  });

  test('coût linéaire : « au CMP Lundi à 14 h » répété', () async {
    await expectCroissanceLineaire((k) async {
      final t = 'Rendez-vous au CMP Lundi à 14 h. ' * k;
      final r = await Ecluse.redact(t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }, n: 300);
  });
}
