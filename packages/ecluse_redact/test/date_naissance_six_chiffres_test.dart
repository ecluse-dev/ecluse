import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1665 : « DDN 030441 » et « né le 191082 » partaient en clair (mesure
/// P2-1661, 400 sur 400), alors que huit chiffres collés sont lus.
void main() {
  /// Les dates masquées, telles que les reçoit la table (chemin du LLM).
  Future<List<String>> dates(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return [
      for (final e in await Ecluse.detect(texte))
        if (e.type.name == 'dateNaissance') e.value,
    ];
  }

  group('six chiffres derrière « DDN » ou « né(e) le »', () {
    const cas = {
      'DDN 280872 - chambre 21': '280872',
      'Ddn : 110183': '110183',
      'ddn=010860': '010860',
      'D.D.N. 311299': '311299',
      'DDN\t030441': '030441',
      'DDN\u00A0030441.': '030441',
      'DDN |030441|': '030441',
      'Né le 191082.': '191082',
      'La patiente, née le 010860, dort.': '010860',
      'né(e) le : 290200': '290200',
      'Né à Quervac le 050505': '050505',
      'NÉE LE 050505': '050505',
      'Né le\u202F050505': '050505',
      'n. le 050505': '050505',
      'DDN\n050505': '050505',
    };
    for (final MapEntry(:key, :value) in cas.entries) {
      test(key, () async => expect(await dates(key), [value]));
    }

    test('la position couvre les six chiffres', () async {
      final e = (await Ecluse.detect('DDN 280872'))
          .singleWhere((e) => e.type.name == 'dateNaissance');
      expect((e.start, e.end), (4, 10));
    });
  });

  group('rejets', () {
    for (final texte in [
      'Lot 030441 reçu',
      'Réf 280872',
      'DDN 990000', // ni jour ni mois
      'DDN 320172', // jour 32
      'DDN 011372', // mois 13
      'DDN 0304412', // sept chiffres
      'Né le 30441', // cinq chiffres
      'né 030441', // sans « le »
      'Reçu le 030441',
      'DDN\n\n030441',
    ]) {
      test(texte, () async => expect(await dates(texte), isEmpty));
    }
  });

  test('huit chiffres collés : inchangé, la date entière', () async {
    expect(await dates('DDN 03041941'), ['03041941']);
  });

  test('avec date de référence : toujours masquée', () async {
    final r = await Ecluse.redact(
      'DDN 280872',
      dateDeReference: (2026, 12, 29),
    );
    expect(r.maskedText, isNot(contains('280872')));
  });
}
