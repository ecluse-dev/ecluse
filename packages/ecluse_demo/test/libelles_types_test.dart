import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// P2-711 : aucun identifiant de type brut (« maladieRare », « ins ») n'est
/// affiché dans le compteur ni dans l'aperçu. La page retombe sur le nom brut
/// du type quand la table de libellés ne le connaît pas : le test vérifie donc
/// que la table connaît **tous les types que produisent les sept exemples**
/// (sur le chemin `Ecluse.redact`, avec la référence chargée comme le fait
/// `bin/serve.dart`) et les types que l'aperçu laisse ajouter à la main.
/// Il lit la page telle que livrée : un type ajouté à un exemple sans libellé
/// fait échouer le test.
void main() {
  final html = File('web/index.html').readAsStringSync();

  /// Paires `clé: 'libellé'` de la constante JavaScript [nom].
  Map<String, String> table(String nom) {
    final debut = html.indexOf('const $nom = {');
    expect(debut, greaterThan(0), reason: nom);
    final corps = html.substring(debut, html.indexOf('};', debut));
    return {
      for (final m in RegExp(r"(\w+): '([^']+)'").allMatches(corps))
        m.group(1)!: m.group(2)!,
    };
  }

  // Types que l'aperçu laisse ajouter à la main (`_typesAjoutables`).
  const ajoutables = {
    'nom',
    'adresse',
    'telephone',
    'email',
    'dateNaissance',
    'etablissement',
    'maladieRare',
  };

  late Set<String> typesDesExemples;

  setUpAll(() async {
    final ref =
        EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
    await ref.rareDiseases.load();
    await ref.firstNameFrequencies.load();
    typesDesExemples = {};
    for (final s in [...demoSamples, ...exemplesMedicoSocial]) {
      final r = await Ecluse.redact(s.text,
          dossier: Dossier(regle: RegleNoms.inclusion),
          riskReference: ref,
          maladiesRares: ref.rareDiseases,
          prenomsInsee: PrenomsInsee(ref.firstNameFrequencies));
      typesDesExemples.addAll(r.entities.map((e) => e.type.name));
    }
  });

  test('les sept exemples sont bien ceux qu\'on contrôle', () {
    expect(demoSamples.length + exemplesMedicoSocial.length, 7);
  });

  for (final nom in ['TYPE_LABELS', 'TYPE_LABELS_UN']) {
    test('$nom : un libellé lisible pour chaque type des exemples', () {
      final libelles = table(nom);
      for (final type in {...typesDesExemples, ...ajoutables}) {
        final l = libelles[type];
        expect(l, isNotNull, reason: '$nom : « $type » sans libellé');
        // Pas d'identifiant camelCase brut (« maladieRare »). Un type d'un
        // seul mot minuscule peut s'écrire comme son libellé (« adresse »).
        if (type != type.toLowerCase()) {
          expect(l, isNot(type), reason: '$nom : « $type » non traduit');
        }
        expect(l, isNot(matches(RegExp(r'[a-zà-ÿ][A-Z]'))),
            reason: '$nom : $l');
      }
    });
  }

  test('le survol d\'une pastille n\'affiche pas le type brut', () {
    expect(html, isNot(contains(r'`${e.type} · confiance')));
  });
}
