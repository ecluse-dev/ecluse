import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1054 : « MME VERDELLET ODILE NÉE LE GOFF » envoyait « LE GOFF » au LLM.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const noms = [
    'ZAVRILLEC',
    'MARTIN',
    'LE GOFF',
    'DE LA TOUR',
    "D'ARCY",
    "L'HERMITE",
    'VAN DER BERG',
    'BREL-QUORVAUX',
  ];
  const tournures = [
    'MME VERDELLET ODILE NÉE ',
    'MR VERDELLET JEAN NÉ ',
    'MME VERDELLET ODILE ÉPOUSE ',
    'MME VERDELLET ODILE VEUVE ',
    'DEMANDE SON FILS ',
    'APPELLE SA FILLE ',
    'APPELLE SA SŒUR ',
    'VOIT SON FRÈRE ',
    'ATTEND SON MARI ',
    'RÉCLAME SA FEMME ',
  ];

  test('le second nom est masqué, en entier', () async {
    for (final t in tournures) {
      for (final n in noms) {
        final sortie = await masque('$t$n');
        for (final mot in n.split(RegExp("[ '-]"))) {
          if (mot.length > 2) {
            expect(sortie, isNot(contains(mot)), reason: '$t$n');
          }
        }
      }
    }
  });

  test('derrière une parenté, un verbe ou une ponctuation suit le nom',
      () async {
    for (final suite in [' PASSE', ' APPELLE DEMAIN', ', MERCI', ' À 15 H']) {
      expect(await masque('DEMANDE SON FILS ZAVRILLEC$suite'),
          isNot(contains('ZAVRILLEC')),
          reason: suite);
    }
  });

  test('« NE » n’est pas « NÉ »', () async {
    final sortie =
        await masque('LE POSTE DE MATHILDE AUGEREAU NE DÉMARRE PLUS.');
    expect(sortie, contains('NE DÉMARRE PLUS'));
  });

  test('deux marqueurs de suite', () async {
    for (final t in [
      'MR ZAVRILLEC JEAN, ÉPOUSE NÉE QUORVAUX',
      'MME VERDELLET ODILE VEUVE NÉE QUORVAUX',
    ]) {
      expect(await masque(t), isNot(contains('QUORVAUX')), reason: t);
    }
  });

  test('les champs « NÉE : » sont lus', () async {
    expect(await masque('NÉE : ZAVRILLEC'), isNot(contains('ZAVRILLEC')));
  });

  test('sans second nom, rien n’est masqué', () async {
    for (final t in [
      'NÉE LE 12 MARS',
      'NÉ À TERME',
      'NÉ PRÉMATURÉ',
      'SON FILS PASSE',
      'SA SŒUR VIENT DEMAIN',
      'SON MARI EST DÉCÉDÉ',
      'APPELLE SA FILLE CE SOIR',
      'SON MARI MÉCONTENT DU MENU',
      'SON FRÈRE ANCIEN FACTEUR PASSE',
      'SA FILLE VIENDRA SAMEDI',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('limite : un nom suivi d’un mot inconnu reste en clair', () async {
    expect(await masque('SON FILS ZAVRILLEC MENUISIER'), contains('ZAVRILLEC'));
  });

  test('le coût reste linéaire sur une longue ligne', () async {
    Future<int> duree(int n) async {
      final ligne = 'MME VERDELLET ODILE NÉE LE GOFF, SON FILS ZAVRILLEC, ' * n;
      final c = Stopwatch()..start();
      await Ecluse.redact(ligne);
      return c.elapsedMilliseconds;
    }

    final petit = await duree(150);
    final grand = await duree(600);
    // Quatre fois plus de texte : moins de dix fois plus de temps.
    expect(grand, lessThan(10 * petit + 500));
  });

  group('décision 285 : premier mot déjà connu, second élément gardé', () {
    for (final t in const [
      'ODILE ZAVRILLEC\nMME VERDELLET ODILE NÉE ZAVRILLEC KERVELLA',
      'ODILE LE GOFF\nMME VERDELLET ODILE NÉE LE GOFF KERVELLA',
      'Mme Blanc. MME VERDELLET ODILE NÉE BLANC KERVELLA',
    ]) {
      test(t, () async {
        expect(
            (await Ecluse.redact(t)).maskedText, isNot(contains('KERVELLA')));
      });
    }

    test('dossier : nom connu par une pièce précédente', () async {
      final d = Dossier();
      await Ecluse.redact('ODILE QUORVAUX', dossier: d);
      final r = await Ecluse.redact('NÉE : QUORVAUX BRELARD', dossier: d);
      expect(r.maskedText, isNot(contains('BRELARD')));
    });
  });
}
