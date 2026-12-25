/// P2-1083 (spec P2-1067, fiche 3) : le détecteur de noms est mémorisé le temps
/// d'un appel à `redact`. La clé porte les patronymes connus, le texte et les
/// réglages ; la reprise rend des entités neuves. Textes inventés.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/src/drapeaux.dart';
import 'package:ecluse_redact/src/heuristics/name_detector.dart';
import 'package:test/test.dart';

const _texte = 'Mme Claire Fabre est suivie. Fabre a revu M. Hugo Martel.';

List<String> _image(List<DetectedEntity> entites) =>
    [for (final e in entites) '$e ${e.value}'];

/// Exécute [corps] dans une mémoire observée et la rend.
Future<Memoire> _observe(Future<void> Function(Memoire m) corps,
    {bool verifie = false}) async {
  final m = Memoire(verifie: verifie);
  await observeMemoire(() => m, () => avecMemoire(() => corps(m)));
  return m;
}

void main() {
  test('relu dans le même appel : repris, mêmes entités, objets neufs',
      () async {
    final horsAppel = const NameDetector().detect(_texte);
    await _observe((m) async {
      final premiere = const NameDetector().detect(_texte);
      final avant = m.reprises;
      final seconde = const NameDetector().detect(_texte);
      expect(m.reprises, greaterThan(avant));
      expect(_image(premiere), _image(horsAppel));
      expect(_image(seconde), _image(horsAppel));
      // Des notes sont posées sur les entités, par identité : une entité
      // reprise ne doit pas porter celles d'une lecture précédente.
      for (var i = 0; i < premiere.length; i++) {
        expect(identical(premiere[i], seconde[i]), isFalse);
      }
      // La liste rendue est à l'appelant : la modifier ne change rien.
      seconde.clear();
      expect(_image(const NameDetector().detect(_texte)), _image(horsAppel));
    });
  });

  test('les patronymes connus et leur ordre sont dans la clé', () async {
    const texte = 'Verdier rappelle demain. Sarrazin aussi.';
    final ensembles = [
      <String>{},
      {'verdier'},
      {'sarrazin'},
      {'verdier', 'sarrazin'},
      {'sarrazin', 'verdier'},
      {'verdier sarrazin'},
    ];
    // Hors d'un appel : lectures sans mémoire.
    final attendus = [
      for (final connus in ensembles)
        _image(NameDetector(knownSurnames: connus).detect(texte)),
    ];
    // Sans quoi la clé pourrait être fausse sans que ce test le voie.
    expect({for (final a in attendus) '$a ${a.length}'}.length, greaterThan(1));
    await _observe((m) async {
      for (var i = 0; i < ensembles.length; i++) {
        final connus = ensembles[i];
        expect(_image(NameDetector(knownSurnames: connus).detect(texte)),
            attendus[i],
            reason: '$connus');
      }
      // Cinq ensembles distincts et un sixième dans un autre ordre : six
      // entrées au moins, aucune partagée.
      expect(m.entrees, greaterThanOrEqualTo(ensembles.length));
    });
  });

  test('mode vérification : aucune divergence sur le détecteur de noms',
      () async {
    final m = await _observe((m) async {
      for (var i = 0; i < 3; i++) {
        const NameDetector().detect(_texte);
        const NameDetector(knownSurnames: {'Fabre'}).detect(_texte);
      }
    }, verifie: true);
    expect(m.reprises, greaterThan(0));
    expect(m.divergences, 0);
  });

  test('rien ne reste après l\'appel', () async {
    final m = await _observe((m) async {
      const NameDetector(knownSurnames: {'Fabre'}).detect(_texte);
      expect(m.entrees, greaterThan(0));
    });
    expect(m.entrees, 0);
  });

  test(
      'une lecture qui remet le témoin de coupure à faux le fait aussi reprise',
      () async {
    void lire() => memoire<String>('essai', 't', () {
          Interrupteurs.coupeTitreAppliquee = false;
          return 'r';
        }, empreinte: (r) => r, remplaceCoupe: true);
    for (final verifie in [false, true]) {
      await _observe((m) async {
        for (var passage = 0; passage < 2; passage++) {
          Interrupteurs.coupeTitreAppliquee = true;
          lire();
          expect(Interrupteurs.coupeTitreAppliquee, isFalse,
              reason: 'passage $passage, vérification $verifie');
        }
        expect(m.reprises, 1);
        expect(m.divergences, 0);
      }, verifie: verifie);
    }
  });
}
