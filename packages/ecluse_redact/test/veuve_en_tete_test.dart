import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1086 (règle 1) : « VEUVE DROUVIER » en tête partait en clair au LLM.
void main() {
  Future<String> masque(String t, {Dossier? d}) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  // 200 patronymes inventés.
  final noms = [
    for (final a in const [
      'DRO', 'ZAV', 'QUOR', 'KER', 'BRE', 'MALV', 'TRIV', 'GOUL', 'PLOUZ', //
      'VERD', 'SORB', 'CHAMB', 'FLOCH', 'GRIMB', 'HOUV', 'LANDR', 'MORV', //
      'NOUV', 'PERR', 'RIOU',
    ])
      for (final b in const [
        'OUVIER', 'ILLEC', 'ELLOU', 'AUDIN', 'EREAU', //
        'ONNEC', 'ASSOT', 'UCHARD', 'IVAUX', 'ELLET',
      ])
        '$a$b',
  ];

  test('200 noms en tête de texte ou de ligne : aucun en clair', () async {
    expect(noms.length, 200);
    const formes = [
      ('', ''),
      ('', ', 84 ANS, ENTRE CE JOUR.'),
      ('', ' REFUSE LA TOILETTE.'),
      ('', ' NE DORT PAS.'),
      ('- ', '. Il ne faut pas la lever.'),
      ('CHAMBRE 12\n', ' APPELLE LA NUIT.'),
    ];
    for (final (avant, apres) in formes) {
      for (final n in noms) {
        final sortie = await masque('${avant}VEUVE $n$apres');
        expect(sortie, isNot(contains(n)), reason: '$avant|$apres $n');
        if (apres.contains('lever')) {
          expect(sortie, contains('Il ne faut pas la lever.'));
        }
      }
    }
  });

  test('particule et élision font partie du nom', () async {
    for (final n in [
      'LE GOFF',
      "L'HERMITE",
      "D'ARCY",
      "N'DIAYE",
      'VAN DER BERG',
    ]) {
      final sortie = await masque('VEUVE $n, 84 ANS.');
      expect(sortie, isNot(contains(n.split(RegExp("[ ']")).last)), reason: n);
    }
  });

  test('un état, un métier ou un complément reste lisible', () async {
    for (final t in const [
      'VEUVE DEPUIS 2019.',
      'VEUVE DE GUERRE.',
      'VEUVE DU MAIRE.',
      'VEUVE. VIT SEULE.',
      'VEUVE AUTONOME.',
      'VEUVE FRAGILE, 90 ANS.',
      'VEUVE NONAGÉNAIRE NE DORT PAS.',
      'VEUVE PARKINSONIENNE.',
      'VEUVE AGRICULTRICE.',
      'VEUVE SANS ENFANT.',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('une autre mention du même texte est masquée', () async {
    final sortie = await masque('VEUVE ZAVRILLEC, 84 ANS.\nZAVRILLEC DORT.');
    expect(sortie, isNot(contains('ZAVRILLEC')));
  });

  test('dossier : la pièce suivante garde ses mots', () async {
    final d = Dossier();
    for (final t in ['VEUVE ZAVRILLEC, 84 ANS.', 'VEUVE FRIPONNE.']) {
      await masque(t, d: d);
    }
    const suite = 'Il ne faut pas la lever, très friponne ce matin.';
    expect(await masque(suite, d: d), suite);
  });

  test('dossier : nom déjà connu', () async {
    final d = Dossier();
    await masque('Mme Zavrillec entre ce jour.', d: d);
    final sortie = await masque('VEUVE ZAVRILLEC DORT PEU', d: d);
    expect(sortie, isNot(contains('ZAVRILLEC')));
  });

  test('le coût reste linéaire avec le nombre de lignes', () async {
    Future<int> duree(int n) async {
      final texte = 'VEUVE ZAVRILLEC, 84 ANS.\n' * n;
      final c = Stopwatch()..start();
      await Ecluse.redact(texte);
      return c.elapsedMilliseconds;
    }

    final petit = await duree(200);
    final grand = await duree(800);
    expect(grand, lessThan(10 * petit + 500));
  });
}
