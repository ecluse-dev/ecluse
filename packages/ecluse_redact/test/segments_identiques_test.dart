import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1563 : une mention dont les segments sont exactement ceux d'une identité
/// la rejoint, même quand d'autres identités partielles la recoupent.
void main() {
  Future<List<String>> masque(List<String> textes, {Dossier? dossier}) async {
    final sorties = <String>[];
    for (final texte in textes) {
      final r = await Ecluse.redact(texte, dossier: dossier);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      sorties.add(r.maskedText);
    }
    return sorties;
  }

  test('nom complet répété après le prénom seul et le nom seul', () async {
    const texte = 'Julie va bien. M. Zorbel est venu. Julie Zorbel sort. '
        'Julie Zorbel repart.';
    const attendu = '[NOM_1] va bien. [NOM_2] est venu. [NOM_3] sort. '
        '[NOM_3] repart.';
    expect(await masque([texte]), [attendu]);
    for (final regle in RegleNoms.values) {
      expect(await masque([texte], dossier: Dossier(regle: regle)), [attendu]);
    }
  });

  test('dossier en inclusion : chaque écriture reprend son numéro', () async {
    expect(
      await masque([
        'M. Zorbel est venu.',
        'Julie va bien.',
        'Julie Zorbel sort.',
        'Julie Zorbel sort.',
        'M. Zorbel est venu.',
      ], dossier: Dossier(regle: RegleNoms.inclusion)),
      [
        '[NOM_1] est venu.',
        '[NOM_2] va bien.',
        '[NOM_3] sort.',
        '[NOM_3] sort.',
        '[NOM_1] est venu.',
      ],
    );
  });

  test('identité complète d\'un document précédent', () async {
    final sorties = await masque([
      'Julie Zorbel sort.',
      'Julie va bien. M. Zorbel est venu. Julie Zorbel sort.',
    ], dossier: Dossier());
    expect(sorties.last, endsWith('[NOM_1] sort.'));
  });

  test('deux personnes de même patronyme gardent deux numéros', () async {
    expect(
      await masque([
        'M. Zorbel est venu. Mme Zorbel est venue. Zorbel sort. '
            'Zorbel repart. M. Zorbel revient. Mme Zorbel revient.'
      ]),
      [
        '[NOM_1] est venu. [NOM_2] est venue. [NOM_3] sort. [NOM_3] repart. '
            '[NOM_1] revient. [NOM_2] revient.',
      ],
    );
  });

  test('un nom ambigu répété ne rejoint pas une autre personne', () async {
    final sorties = await masque([
      'Julie Zorbel sort. Marc Zorbel entre. M. Zorbel appelle. '
          'M. Zorbel rappelle. Léa Zorbel arrive.',
    ]);
    final jetons = RegExp(r'\[NOM_(\d+)(?:\.\d+)?\]')
        .allMatches(sorties.single)
        .map((m) => m[1])
        .toList();
    expect(jetons[3], jetons[2]);
    expect(jetons.last, isNot(anyOf(jetons[0], jetons[1], jetons[2])));
  });
}
