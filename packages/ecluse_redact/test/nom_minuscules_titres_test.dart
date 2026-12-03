import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-345 : « Me » (maître), « Mgr » et « Prof » sont des civilités du
/// détecteur des noms en minuscules.
///
/// Pourquoi : P2-338 (#620) a mesuré « Rdv avec Me julien chevrier demain »,
/// où « chevrier » restait en clair (34 à 44 % des caractères du nom) : le
/// détecteur ne connaissait ni « me », ni « mgr », ni « prof », et lisait
/// « me julien » comme un couple prénom + nom. Garde : « me » est aussi le
/// pronom (« il me dit »), « prof » aussi un mot courant (« le prof principal ») ;
/// ils ne valent civilité que devant un prénom connu (« prof. » avec son
/// point : un patronyme seul suffit, comme « dr. »).
///
/// Chemin : `Ecluse.redact` (ce que reçoit le LLM). Textes synthétiques.
void main() {
  group('Me, Mgr, Prof devant un nom en minuscules', () {
    const gabarits = [
      'Rdv avec TITRE julien chevrier demain.',
      'rdv avec TITRE julien chevrier demain',
      'Rdv avec TITRE julien chevrier à Dijon lundi.',
    ];
    for (final titre in ['Me', 'Mgr', 'Prof.', 'Prof', 'me', 'mgr', 'prof.']) {
      for (final g in gabarits) {
        test('$titre : « ${g.replaceFirst('TITRE', titre)} »', () async {
          final t = g.replaceFirst('TITRE', titre);
          final r = await Ecluse.redact(t);
          expect(r.maskedText, isNot(contains('julien')), reason: t);
          expect(r.maskedText, isNot(contains('chevrier')), reason: t);
        });
      }
    }

    test('« Mgr chevrier » : le patronyme seul est masqué', () async {
      const t = 'rdv avec mgr chevrier demain';
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('chevrier')));
    });

    test('« prof. chevrier » (avec point) : le patronyme seul est masqué',
        () async {
      const t = 'rdv avec prof. chevrier demain';
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('chevrier')));
    });

    test('la restauration rend le texte d\'origine', () async {
      for (final t in [
        'Rdv avec Me julien chevrier demain.',
        'rdv avec mgr julien chevrier demain',
        'Rdv avec Prof. julien chevrier à Dijon lundi.',
      ]) {
        final r = await Ecluse.redact(t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t, reason: t);
        for (final e in r.entities) {
          expect(t.substring(e.start, e.end), e.value, reason: t);
        }
      }
    });
  });

  group('Faux amis : rien n\'est masqué', () {
    const pronoms = [
      'il me dit que c\'est fait',
      'elle me parle de son fils',
      'rdv demain, il me rappelle',
      'le patient me demande un verre d\'eau',
      'merci de me renvoyer le dossier',
      'il me semble fatigué ce matin',
      'ça me paraît stable',
      'me voici de retour au foyer',
      'je me lave seul et il me aide',
      'me transmettre le compte rendu',
    ];
    for (final t in pronoms) {
      test('pronom « me » : « $t »', () async {
        final r = await Ecluse.redact(t);
        expect(r.maskedText.contains('[NOM'), isFalse, reason: r.maskedText);
      });
    }

    const profs = [
      'le prof principal est absent',
      'le prof stagiaire est arrivé',
      'un prof référent suit le résident',
      'prof de sport le mardi',
      'mgr',
    ];
    for (final t in profs) {
      test('mot courant : « $t »', () async {
        final r = await Ecluse.redact(t);
        expect(r.maskedText.contains('[NOM'), isFalse, reason: r.maskedText);
      });
    }
  });

  test('limite connue : « me » + prénom homographe + mot nu est masqué',
      () async {
    // Mesuré (P2-345, LIMITES.md) : 2 documents sur 360 du corpus
    // `generate_corpus_pronom_me.py`. Ce test fixe la limite, il ne la
    // juge pas : si elle disparaît, mettre à jour LIMITES.md. Depuis P2-343,
    // « me » (titre) reste en clair, hors du masque : le pronom reste lisible,
    // seul le mot nu qui suit est masqué.
    final r = await Ecluse.redact('il me marie lundi');
    expect(r.maskedText, 'il me [NOM_1]');
  });
}
