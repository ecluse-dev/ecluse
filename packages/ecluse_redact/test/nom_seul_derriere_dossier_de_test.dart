import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-799 (proposition 1 de P2-793) : un nom d'un seul mot, sans prénom ni
/// capitale, derrière « dossier de », « à la demande de » ou « entretien avec »
/// restait en clair (« dossier de rousseau. bilan fait. », 60 / 60 en
/// minuscules et en capitales). Textes synthétiques ; chemin mesuré :
/// `Ecluse.redact` (ce que reçoit le LLM) puis `restore`.
void main() {
  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  group('un nom seul derrière le contexte est masqué', () {
    for (final (texte, reste) in <(String, String)>[
      ('dossier de rousseau. bilan fait.', 'rousseau'),
      ('le dossier de tardivaux est incomplet.', 'tardivaux'),
      ('dossier de kersale, à classer.', 'kersale'),
      ('merci de préparer le dossier de seive.', 'seive'),
      ('LE DOSSIER DE BOITTIAUX A ÉTÉ TRANSMIS HIER.', 'BOITTIAUX'),
      ('DOSSIER DE ROUSSEAU. BILAN FAIT.', 'ROUSSEAU'),
      ('à la demande de ferrandou, le suivi est transmis.', 'ferrandou'),
      ('entretien avec ferrandou hier matin.', 'ferrandou'),
      ("suite à l'entretien avec kerlo, le suivi est maintenu.", 'kerlo'),
      ("SUITE À L'ENTRETIEN AVEC KERLO, LE SUIVI EST MAINTENU.", 'KERLO'),
      ('suite à l’entretien avec reynaud, le suivi est maintenu.', 'reynaud'),
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r.maskedText, isNot(contains(reste)), reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  // Décision 212 : derrière une élision, la règle du mot seul ne doit rien
  // retirer au masque que la base posait sur le reste du nom ou sur
  // l'établissement (11 régressions de la sonde, PR #1275).
  group('élision : le reste du nom et l’établissement restent masqués', () {
    for (final (texte, restes) in <(String, List<String>)>[
      (
        "L'ENTRETIEN AVEC BOULANGER ÉPOUSE LAMBERT, 25000 BESANÇON.",
        ['LAMBERT', 'BOULANGER']
      ),
      ("L'ENTRETIEN AVEC FERRANDOU CHEVRIER JULIEN.", ['JULIEN', 'CHEVRIER']),
      ("L'ENTRETIEN AVEC ROUSSEAU PERROT JULIEN.", ['JULIEN', 'PERROT']),
      (
        "COMPTE RENDU D'ENTRETIEN AVEC FERRANDOU CHEVRIER JULIEN.",
        ['JULIEN', 'CHEVRIER']
      ),
      (
        "lors de l'entretien avec rousseau marie claude dupont.",
        ['dupont', 'marie']
      ),
      ("JUSQU'À LA DEMANDE DE ROUSSEAU ÉPOUSE LAMBERT.", ['LAMBERT']),
      ("l'entretien avec ferrandou clinique mirabeau.", ['mirabeau']),
      ("l'entretien avec ferrandou ehpad bellevue.", ['bellevue']),
      ("l'entretien avec ferrandou foyer mirabeau, hier.", ['mirabeau']),
      ("l'entretien avec ferrandou hôpital mirabeau.", ['mirabeau']),
      ("L'ENTRETIEN AVEC FERRANDOU HÔPITAL MIRABEAU.", ['MIRABEAU']),
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        for (final reste in restes) {
          expect(r.maskedText, isNot(contains(reste)), reason: texte);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('compléments de dossier et mots outils : rien de masqué', () {
    for (final texte in [
      'dossier de bilan.',
      'le dossier de mesure est prêt.',
      'dossier de travail, à classer.',
      'le dossier de presse est prêt.',
      'dossier de projet. suite demain.',
      'le dossier de retard est classé.',
      "suite à l'entretien avec travaux, le suivi est maintenu.",
      'à la demande de contrôle ; urgence confirmée.',
      'merci de préparer le dossier de demande.',
      'le dossier de soins est complet.',
      'le dossier de la voisine est complet.',
      'le dossier de est perdu.',
      'dossier de 12 pages.',
      // Casse ordinaire : un nom y porte sa capitale, la règle ne joue pas.
      'Le dossier de presse prêt est parti à la Préfecture.',
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty,
            reason: texte);
      });
    }
  });

  group('homonymes écartés exprès (décision 136) : signalés, pas masqués', () {
    test('un verbe conjugué reste en clair, avec avertissement', () async {
      final r = await masque('le dossier de trouve a été transmis hier.');
      expect(r.maskedText, contains('trouve'));
      expect(r.warnings.where((w) => w.contains('à vérifier')), isNotEmpty);
    });
    test('un sigle ou un organisme à capitales n\'est pas pris pour un nom',
        () async {
      for (final t in [
        'Le dossier de PRADO a été transmis hier.',
        'Note : le dossier de URSSAF est transmis.',
      ]) {
        final r = await masque(t);
        expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty,
            reason: t);
      }
    });
  });

  group('voisins : le nom seul ne change pas le reste', () {
    test('code postal et ville voisins restent masqués', () async {
      final r = await masque('dossier de ferrandou, 25000 besançon.');
      expect(r.maskedText, isNot(contains('ferrandou')));
      expect(r.maskedText, isNot(contains('25000')));
    });
    test('nom entier ou rien : prénom connu + patronyme', () async {
      final r = await masque('le dossier de tuteur julien chevrier est noté.');
      expect(r.maskedText, isNot(contains('chevrier')));
      expect(r.maskedText, isNot(contains('julien')));
    });
  });
}
