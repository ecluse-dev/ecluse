// Traçage de P2-387 : une adresse que `AdresseDetector.detect` trouve sur le
// texte, mais que `Ecluse.redact` laisse en clair.
//
// Chemin mesuré : chaque étape est nommée. Les étapes 1 et 4 passent par le
// chemin du produit (`Ecluse.detect`, qui est ce que lit `Ecluse.redact`) ;
// l'étape 2 rejoue la vue de détection (copie de `_coupuresDeLigne` de
// `normalisation_du_texte.dart`, privée) ; l'étape 3 lit le détecteur seul sur
// cette vue. Textes synthétiques ; la sortie ne contient que des empans et des
// types, jamais le texte lu au-delà des cas ci-dessous.
//
// Usage, depuis `packages/ecluse_redact` :
//     dart run tool/trace_adresse_perdue.dart
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';

const _blancs = r' \t  -  　';

/// Copie de `_coupuresDeLigne` (normalisation_du_texte.dart) : fin de ligne
/// après un chiffre (ou `/ . -`), avant un chiffre ; après un chiffre elle
/// devient une espace.
final _coupure =
    RegExp('(?<=[0-9/.\\-]|[0-9][A-Z])[$_blancs]*\\r?\\n[$_blancs]*'
        r'(?=[0-9]|[A-Z][0-9])');

String _vue(String t) => t.replaceAllMapped(_coupure, (m) {
      final avant = t.codeUnitAt(m.start - 1);
      return (avant >= 0x30 && avant <= 0x39) ? ' ' : '';
    });

String _e(List<DetectedEntity> es) => es.isEmpty
    ? '(aucune)'
    : es.map((e) => '${e.type.name}[${e.start}-${e.end}]').join(' ');

Future<void> main() async {
  const adresse = AdresseDetector();
  const cas = [
    // Lues par P2-385 : perdues.
    'BP 42\n25000\nBesançon',
    'Né le 12/03/1950\n25000\nBesançon',
    'Appartement 12\n25000\nBesançon',
    // Témoins : même structure, mais la ligne d'avant ne finit pas par un
    // chiffre. Seule la dernière lettre de la ligne change.
    'BP quarante\n25000\nBesançon',
    'Né le 12 mars\n25000\nBesançon',
    'Appartement douze\n25000\nBesançon',
    // Ligne d'avant finissant par un chiffre, avec une ligne vide : pas de
    // recollage (jamais à travers une ligne vide).
    'BP 42\n\n25000\nBesançon',
  ];
  for (final t in cas) {
    final libelle = t.replaceAll('\n', '⏎');
    final vue = _vue(t);
    final recolle = vue != t;
    final surTexte = adresse.detect(t);
    final surVue = adresse.detect(vue);
    final produit = await Ecluse.detect(t);
    print('cas : $libelle');
    print('  1. AdresseDetector sur le texte      : ${_e(surTexte)}');
    print('  2. vue de détection recollée         : '
        '${recolle ? 'oui, ${vue.replaceAll('\n', '⏎')}' : 'non'}');
    print('  3. AdresseDetector sur la vue        : ${_e(surVue)}');
    print('  4. Ecluse.detect (entités finales)   : ${_e(produit)}');
    final r = await Ecluse.redact(t);
    final cp = t.indexOf('25000');
    final clair =
        r.maskedText.contains('25000') || r.maskedText.contains('Besançon');
    print('     (cp à $cp) Ecluse.redact : '
        '${clair ? 'CODE POSTAL OU COMMUNE EN CLAIR' : 'masqué'}');
  }
}
