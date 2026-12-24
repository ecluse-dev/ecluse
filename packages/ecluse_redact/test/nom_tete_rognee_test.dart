import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/tete_de_nom.dart';
import 'package:test/test.dart';

/// P2-1043 : le mot placé devant un nom reste lisible ; personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  group('le mot de devant redevient lisible', () {
    const cas = [
      ('LE CONGÉ DE CAPUCINE VERRIER EST REFUSÉ.', 'CONGÉ DE [NOM_1]'),
      ('BIENVENUE A OUSMANE DANS L\'EQUIPE.', 'BIENVENUE A [NOM_1]'),
      ('SURVEILLER AMINE PENDANT LA DÉCOUPE.', 'SURVEILLER [NOM_1]'),
      ('L\'aide-soignante Maëlle Tanguy passe.', 'L\'aide-soignante [NOM_1]'),
      ('VOTRE FRERE MATHIEU DEMANDE UN AVIS.', 'VOTRE FRERE [NOM_1]'),
      ('LE FRERE DE MAXIME TROUILLARD VIENT.', 'LE FRERE DE [NOM_1]'),
    ];
    for (final (texte, attendu) in cas) {
      test(attendu, () async {
        expect(await masque(texte), contains(attendu));
      });
    }
  });

  group('une particule reste en tête du nom', () {
    const noms = [
      'LE FLOCH', 'DE VILLEMEUR', 'DE MARTIN', 'LE FRERE', 'LA VILLEMEUR', //
      'DE LA TOUR', 'DU PARC', 'LE VEILLEUR',
    ];
    const contextes = [
      'RETOUR DE ', 'LE CONGÉ DE ', 'SURVEILLER ', 'LE STAGIAIRE ', //
      'NOM DE ', 'LA KINE ',
    ];
    for (final nom in noms) {
      test(nom, () {
        for (final contexte in contextes) {
          final texte = '$contexte$nom.';
          final entite = DetectedEntity(
            type: EntityType.nom,
            start: contexte.length,
            end: contexte.length + nom.length,
            value: nom,
            confidence: 0.9,
          );
          expect(rogneTetesDeNom(texte, [entite]).single.start, entite.start,
              reason: texte);
        }
      });
    }
  });

  group('décision 281 : un patronyme possible reste masqué', () {
    for (final (texte, mot) in const [
      ('Nom : SEUL Marie', 'SEUL'),
      ('Patient : POUR Anne', 'POUR'),
      ('LAISSER Julie, née le 04/05/1941.', 'LAISSER'),
      ('SEUL Martin, 25000 Besançon.', 'SEUL'),
      ('Dossier: DE MARTIN Hélène', 'DE'),
      ('LE FILS DE MARTIN Paul APPELLE.', 'DE'),
      ('Famille Le Kine Marie', 'Kine'),
      ('L\'IDE Sophie Brunet a appelé.', 'IDE'),
      ('MME VERDELLET ODILE ÉPOUSE L\'HERMITE.', 'HERMITE'),
      ('MME DURAND SOPHIE ÉPOUSE D\'ARVELIN.', 'ARVELIN'),
    ]) {
      test(texte, () async {
        expect(await masque(texte), isNot(matches('\\b$mot\\b')));
      });
    }
  });

  test('derrière une civilité, rien n\'est rogné', () async {
    final sortie = await masque('M. SEUL CÉDRIC DORT.');
    expect(sortie, isNot(contains('SEUL')));
  });
}
