/// P2-906 : « Centre hospitalier de Vesoul » (C majuscule, h minuscule) sortait
/// en clair. Noms de lieux fabriqués ou communes, aucune donnée réelle.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  group('le nom est masqué avec son type', () {
    const formes = [
      'Centre hospitalier de Vesoul',
      'Centre hospitalier de Vaurimont',
      'Centre hospitalier d’Ornancey',
      "Centre hospitalier d'Ornancey",
      'Centre hospitalier de la Brelogne',
      'Centre hospitalier de l’Ognon',
      'Centre hospitalier du Val de Brel',
      'Centre hospitalier universitaire de Talignac',
      'centre hospitalier universitaire de Talignac',
      'Centre hospitalier Universitaire de Talignac',
    ];
    for (final forme in formes) {
      test(forme, () async {
        final texte = 'Admission au $forme prévue lundi.';
        final r = await Ecluse.redact(texte);
        final e = r.entities.single;
        expect(e.type, EntityType.etablissement);
        expect(texte.substring(e.start, e.end), forme);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }

    test('le nom ne traverse pas la fin de ligne', () async {
      const texte = 'Centre hospitalier de Vaurimont\nService de gériatrie.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('\nService de gériatrie.'));
      expect(r.maskedText, isNot(contains('Vaurimont')));
    });
  });

  // « le centre hospitalier ferme » et « un centre hospitalier de proximité »,
  // témoins de la fiche, sont DÉJÀ masqués avant P2-906 (lecture sans casse) :
  // ils ne sont pas repris ici, et cette tâche ne démasque rien.
  group('les emplois sans nom restent intacts', () {
    const temoins = [
      'Centre hospitalier de Référence.',
      'Centre hospitalier de Jour.',
      'Centre hospitalier de la Direction.',
      'Centre hospitalier de Gériatrie.',
      'Centre hospitalier de Soins.',
      'Le Centre hospitalier. Depuis lundi, rien ne change.',
    ];
    for (final texte in temoins) {
      test(texte, () async {
        expect(await masque(texte), texte);
      });
    }
  });

  // Sonde de la PR #1412 : un nom lié par une espace insécable, à cheval sur la
  // fin du nom lu, ne doit jamais repartir en clair.
  group('un nom lié par une insécable reste masqué', () {
    const cas = {
      'Sortie du Centre hospitalier de Vaurimont Solène\u00A0Vasseur ce jour.':
          ['Solène', 'Vasseur'],
      'Sortie du Centre hospitalier de Solène \u00A0Vasseur ce jour.': [
        'Solène',
        'Vasseur'
      ],
      'Sortie du Centre hospitalier de Djibril\u202FVasseur ce jour.': [
        'Djibril',
        'Vasseur'
      ],
      'Admission au Centre hospitalier de Saint\u00A0Ornel prévue lundi.': [
        'Ornel'
      ],
    };
    cas.forEach((texte, noms) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        for (final nom in noms) {
          expect(r.maskedText, isNot(contains(nom)));
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    });
  });

  test('le nom de l\'hôpital reste lu devant la personne', () async {
    final r = await Ecluse.redact(
        'Sortie du Centre hospitalier de Vaurimont Solène\u00A0Vasseur.');
    expect(r.maskedText, isNot(contains('Vaurimont')));
  });
}
