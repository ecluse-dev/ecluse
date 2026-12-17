import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-701 : après #1109 (P2-675), la sonde a mesuré des faux positifs sur des
/// « mots d'usage » d'un dossier derrière « dossier de », « à la demande de »
/// ou « entretien avec » : deux mots communs, aucun nom, masqués en `[NOM_1]`
/// parce qu'aucun n'était dans `_motsDeDossier` (30 % puis 20 % des témoins de
/// la famille, seuil de 10 %). Textes synthétiques ; chemin mesuré :
/// `Ecluse.redact` (ce que reçoit le LLM) puis `restore`.
void main() {
  const motsUsage = [
    'orientation professionnelle',
    'mutuelle obligatoire',
    'bilan annuel',
    'accueil temporaire',
    'hébergement permanent',
    'appui technique',
    'mesure judiciaire',
    'placement familial',
    'arrêt travail',
  ];

  group('mots d\'usage derrière un contexte : aucun nom masqué', () {
    for (final mots in motsUsage) {
      for (final (avant, apres) in const [
        ('le dossier de', 'est complet.'),
        ('à la demande de', ', transmis.'),
        ('entretien avec', 'demain.'),
      ]) {
        final minuscules = '$avant $mots $apres';
        for (final texte in [
          minuscules,
          minuscules.toUpperCase(),
          '${minuscules[0].toUpperCase()}${minuscules.substring(1)}',
        ]) {
          test(texte, () async {
            final r = await Ecluse.redact(texte);
            expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty,
                reason: texte);
            expect(Ecluse.restore(r.maskedText, r.mapping), texte);
          });
        }
      }
    }
  });

  // Le nom reste masqué en entier : contexte, mot d'usage, puis un nom que la
  // règle de P2-675 ou le gazetteer lit comme avant.
  group('contexte + mot d\'usage + nom : le nom est masqué en entier', () {
    for (final (texte, nom) in const [
      (
        'le dossier de orientation professionnelle nathalie dupuis-kervadec est complet.',
        'nathalie dupuis-kervadec'
      ),
      (
        'à la demande de mesure judiciaire julien chevrier, transmis.',
        'julien chevrier'
      ),
      (
        'entretien avec bilan annuel marie-claire aubry demain.',
        'marie-claire aubry'
      ),
      (
        'le dossier de placement familial jean-pierre martin est complet.',
        'jean-pierre martin'
      ),
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        for (final mot in nom.split(RegExp(r'[ -]'))) {
          expect(r.maskedText, isNot(contains(mot)), reason: texte);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('un nom inconnu derrière le contexte reste masqué (P2-675)', () {
    for (final texte in [
      'le dossier de yaroslav vasseur est incomplet.',
      'entretien avec souleymane aubry hier matin.',
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains('vasseur')), reason: texte);
        expect(r.maskedText, isNot(contains('aubry')), reason: texte);
      });
    }
  });
}
