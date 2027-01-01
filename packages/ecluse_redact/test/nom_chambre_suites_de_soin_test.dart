import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1611 : « chute », « douleur », « à revoir » derrière un nom de chambre
/// (`agent/specs/P2-1601.md`). Personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte, dossier: Dossier(regle: RegleNoms.inclusion)))
          .maskedText;

  group('suite de soin : le nom est masqué', () {
    const cas = [
      'Ch 6 Zelgof chute sans gravité',
      'Ch 6 Zelgof chutes à répétition',
      'Ch. 6 : Zelgof douleur 4/10',
      'chambre 6 : Zelgof douleurs au dos',
      'lit 4 Zelgof à revoir',
      'Ch 6 Zelgof à revoir demain.',
    ];
    for (final texte in cas) {
      test(texte, () async {
        expect(await masque(texte), isNot(contains('Zelgof')));
      });
    }
  });

  group('mot du soin : rien n\'est masqué', () {
    const cas = [
      'Ch 6 Sonnette à revoir',
      'Ch 2 Pansement à revoir',
      'Ch 3 Risque chute',
      'Ch 4 Protocole douleur',
      'Ch 5 Traitement à revoir',
      'Ch 6 Zelgof à ranger',
    ];
    for (final texte in cas) {
      test(texte, () async {
        expect(await masque(texte), isNot(contains('[NOM_')));
      });
    }
  });

  test('la restauration rend le texte exact', () async {
    const texte = 'Ch 6 Zelgof chute\nCh 7 Quorvaux à revoir';
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}
