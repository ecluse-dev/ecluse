import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/extension_nom.dart';
import 'package:test/test.dart';

/// P2-739 (verdict de la sonde, 2e passage sur #1220) : quand K1 puis K2
/// étendent le même nom, le dossier doit garder le patronyme que `main`
/// établissait (N7, `valeurPourEtat`) : repris seul dans la pièce suivante, il
/// reste masqué. Noms synthétiques ; chemin mesuré : `Ecluse.redact` avec un
/// `Dossier` de deux pièces (ce que reçoit le LLM).
void main() {
  Future<(String, String)> deuxPieces(String p1, String p2,
      {bool sansK1 = false, bool sansK2 = false}) async {
    Future<(String, String)> corps() async {
      final d = Dossier();
      final a = await Ecluse.redact(p1, dossier: d);
      final b = await Ecluse.redact(p2, dossier: d);
      return (a.maskedText, b.maskedText);
    }

    var f = corps;
    if (sansK1) {
      final g = f;
      f = () async =>
          await sansExtensionNom(ContexteNom.k1, () async => await g());
    }
    if (sansK2) {
      final g = f;
      f = () async =>
          await sansExtensionNom(ContexteNom.k2, () async => await g());
    }
    return f();
  }

  const liens = ['ep.', 'épouse'];
  const contextes = ['dossier de', 'à la demande de', 'entretien avec'];
  const noms = [
    ('julien', 'caldeier', 'varsaot', 'delmotin'),
    ('mme', 'talverne', 'varsaot', 'mirtaval'),
  ];
  const reprises = ['{p} rappelle demain.', '{P} rappelle demain.'];

  group('K1 puis K2 sur le même nom : le patronyme reste retenu', () {
    for (final c in contextes) {
      for (final l in liens) {
        for (final (pre, pat, mid, conj) in noms) {
          for (final r in reprises) {
            final p1 = '$c $pre $pat $mid $l $conj. bilan fait.';
            final cap = pat[0].toUpperCase() + pat.substring(1);
            final p2 = r.replaceAll('{p}', pat).replaceAll('{P}', cap);
            test('$p1 ⏵ $p2', () async {
              final (_, base) =
                  await deuxPieces(p1, p2, sansK1: true, sansK2: true);
              final (_, tete) = await deuxPieces(p1, p2);
              // Le patronyme masqué par `main` reste masqué.
              if (!base.toLowerCase().contains(pat)) {
                expect(tete.toLowerCase().contains(pat), isFalse,
                    reason: 'patronyme en clair dans la pièce suivante');
              }
            });
          }
        }
      }
    }
  });
}
