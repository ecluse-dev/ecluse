import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1086, règle 2 : le second mot d'un nom en capitales restait en clair
/// derrière « NÉE », « VEUVE », « SA FEMME »… Tous les noms sont inventés.
void main() {
  Future<String> masque(String texte, {Dossier? dossier}) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const debuts = [
    'ZAVR',
    'QUOR',
    'BREL',
    'KERV',
    'DROU',
    'MALV',
    'GAUD',
    'LOUV'
  ];
  const fins = ['ILLEC', 'VAUX', 'ELOT', 'INEAU', 'ASSOT'];
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f'
  ];

  List<String> clairs(String texte, String nom) => [
        for (final mot in nom.split(' '))
          if (RegExp('(?<![\\w-])$mot(?![\\w-])').hasMatch(texte)) mot
      ];

  const tournures = [
    'MME VERDELLET NÉE {}.',
    'MR ZAVRILLEC, ÉPOUSE {}.',
    'VEUVE {} NE DORT PAS.',
    'SA FEMME {}.',
    'SON MARI {}, VU CE JOUR.',
    'SA SŒUR {} APPELLE.',
  ];

  for (final particule in ['DOS', 'DA', 'BEN', 'BEN HADJ', 'EL HADJ']) {
    test('« $particule NOM » : rien en clair, 40 noms × 6 tournures', () async {
      final fuites = <String>[];
      for (final t in tournures) {
        for (final n in noms) {
          final nom = '$particule $n';
          final sortie = await masque(t.replaceFirst('{}', nom));
          if (clairs(sortie, nom).isNotEmpty) fuites.add(t);
        }
      }
      expect(fuites, isEmpty);
    });
  }

  test('deux noms après un premier mot lu : le second n’est plus en clair',
      () async {
    for (final n in noms) {
      final nom = '$n HAUTIER';
      final sortie = await masque('MME VERDELLET NÉE $nom.');
      expect(clairs(sortie, nom), isEmpty);
    }
  });

  test('second mot repris seul : même texte et pièce suivante, négation gardée',
      () async {
    final dossier = Dossier();
    final premier = await masque(
        'MME VERDELLET NÉE BEN HADJ ZAVRILLEC. ZAVRILLEC RAPPELLERA.',
        dossier: dossier);
    expect(premier, isNot(contains('ZAVRILLEC')));
    final suivant = await masque(
        'ZAVRILLEC RAPPELLERA. Il ne faut pas la lever.',
        dossier: dossier);
    expect(suivant, isNot(contains('ZAVRILLEC')));
    expect(suivant, contains('Il ne faut pas la lever.'));
  });

  test('la particule masquée n’est pas apprise : « DOS » reste le dos',
      () async {
    final dossier = Dossier();
    await masque('SA FEMME DOS ZAVRILLEC.', dossier: dossier);
    final suivant =
        await masque('Dos rouge ce matin. DOS À SURVEILLER.', dossier: dossier);
    expect(suivant, 'Dos rouge ce matin. DOS À SURVEILLER.');
  });

  test(
      'sans particule ni premier mot lu, ou métier derrière un nom : rien '
      'de plus n’est masqué', () async {
    const textes = [
      'SA FEMME AIDE SOIGNANTE.',
      'SON MARI OUVRIER AGRICOLE.',
      'VEUVE PORTEUR SAIN',
      'SON MARI DOS BLOQUÉ.',
      'SA FEMME DOS ROND.',
      'SON MARI BEL HOMME.',
    ];
    for (final t in textes) {
      expect(await masque(t), t);
    }
    expect(await masque('MME VERDELLET NÉE ZAVRILLEC MENUISIER.'),
        endsWith('MENUISIER.'));
  });

  test('coût linéaire : 2 000 et 8 000 tournures', () async {
    Future<int> duree(int n) async {
      final texte = 'SA FEMME BEN HADJ ZAVRILLEC.\n' * n;
      final chrono = Stopwatch()..start();
      const NameDetector().detect(texte);
      return chrono.elapsedMilliseconds;
    }

    final petit = await duree(2000);
    final grand = await duree(8000);
    expect(grand, lessThan(petit * 12 + 2000));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
