import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/extension_nom.dart';
import 'package:test/test.dart';

/// P2-740 (décision 196) : quand K3 étend un nom déjà étendu par K1 ou K2, le
/// dossier garde le patronyme que `main` établissait (N7), comme pour K1 puis K2
/// (`extension_nom_k1_k2_dossier_test.dart`). Noms synthétiques ; chemin mesuré :
/// `Ecluse.redact` avec un `Dossier` de deux pièces (ce que reçoit le LLM).
void main() {
  Future<String> piece2(String p1, String p2, {required bool sans}) {
    Future<String> corps() async {
      final d = Dossier();
      await Ecluse.redact(p1, dossier: d);
      return (await Ecluse.redact(p2, dossier: d)).maskedText;
    }

    if (!sans) return corps();
    return sansExtensionNom(
        ContexteNom.k1,
        () => sansExtensionNom(
            ContexteNom.k2, () => sansExtensionNom(ContexteNom.k3, corps)));
  }

  const contextes = ['dossier de', 'à la demande de', 'entretien avec'];
  // (texte du premier nom jusqu'au second terme, patronyme à reprendre)
  const noms = [
    ('julien caldeier varsaot / delmotin', 'caldeier'),
    ('mme talverne varsaot ep. mirtaval / berdoin', 'talverne'),
    ('lucas brenval ep. sarvoie / quentavel', 'brenval'),
    ('anaïs pellorin varsaot épouse dumarec / vessin', 'pellorin'),
  ];
  const reprises = ['{p} rappelle demain.', '{P} rappelle demain.'];

  group('K3 après K1 ou K2 : le patronyme reste retenu', () {
    for (final c in contextes) {
      for (final (corpsNom, pat) in noms) {
        for (final r in reprises) {
          final p1 = '$c $corpsNom. bilan fait.';
          final cap = pat[0].toUpperCase() + pat.substring(1);
          final p2 = r.replaceAll('{p}', pat).replaceAll('{P}', cap);
          test('$p1 ⏵ $p2', () async {
            final base = await piece2(p1, p2, sans: true);
            final tete = await piece2(p1, p2, sans: false);
            if (!base.toLowerCase().contains(pat)) {
              expect(tete.toLowerCase().contains(pat), isFalse,
                  reason: 'patronyme en clair dans la pièce suivante');
            }
          });
        }
      }
    }
  });
}
