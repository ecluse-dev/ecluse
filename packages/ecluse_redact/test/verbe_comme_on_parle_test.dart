import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1477 (reprise de P2-1431, elle-même de P2-1336) : « gauthier veux sortir ».
/// Personnes inventées.
void main() {
  const prenoms = [
    'gauthier', 'julien', 'sophie', 'karim', 'léa', //
    'paul', 'nadia', 'hugo', 'claire', 'mehdi',
  ];

  test('100 phrases de la forme accordée : le verbe reste lisible', () async {
    final fautes = <String>[];
    var total = 0;
    for (final prenom in prenoms) {
      for (final suite in const [
        'veux sortir', 'peux venir', 'veux partir', 'peux rester', //
        'veux pas', 'peux plus', 'veux rien dire', 'veux.', 'peux ?', //
        'veux manger ce soir',
      ]) {
        total++;
        final texte = '$prenom $suite';
        final r = (await Ecluse.redact(texte)).maskedText;
        if (r != '[NOM_1] $suite') fautes.add('$texte -> $r');
      }
    }
    expect(total, 100);
    expect(fautes, isEmpty);
  });

  test('le dossier n’apprend pas le verbe', () async {
    for (final verbe in const ['veux', 'peux']) {
      final dossier = Dossier();
      await Ecluse.redact('gauthier $verbe sortir', dossier: dossier);
      final r = await Ecluse.redact('je $verbe partir', dossier: dossier);
      expect(r.maskedText, 'je $verbe partir');
    }
  });

  // Les formes de la sonde de P2-1336 : derrière une civilité, ou devant un
  // autre mot, le verbe reste pris avec le nom.
  test('derrière une civilité, le nom qui suit reste masqué', () async {
    final fautes = <String>[];
    for (final verbe in const ['veux', 'peux']) {
      for (final texte in [
        'mme sophie $verbe martin',
        'mme sophie $verbe quorvaux',
        'dr paul $verbe lefevre',
        'mme sophie $verbe de quorvaux',
        'mme de marie $verbe martin',
        'mme sophie\u00a0$verbe\u00a0martin',
        'mme sophie\t$verbe martin',
      ]) {
        final r = (await Ecluse.redact(texte)).maskedText;
        for (final secret in const ['martin', 'quorvaux', 'lefevre']) {
          if (r.contains(secret)) fautes.add('$texte -> $r');
        }
      }
    }
    expect(fautes, isEmpty);
  });

  test('sans la suite accordée, « veux » reste masqué', () async {
    for (final texte in const [
      'paul veux',
      'paul veux, né le 12/03/1950',
      'mme sophie veux',
      'M. paul veux sortir',
      'Vu Paul Veux ce matin',
      'entretien avec paul veux demain',
      'paul veux\nsortir',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText.toLowerCase(),
          isNot(contains('veux')),
          reason: texte);
    }
  });

  // Sonde de #2075 : une garde sur le mot d'avant ne suffisait pas. Le prénom
  // doit ouvrir sa ligne ; rien ne peut alors le précéder.
  test('précédé d’un mot sur sa ligne, le verbe reste masqué', () async {
    final fautes = <String>[];
    for (final avant in const [
      'mme quorvaux ', 'mme zelgof ', 'mme d’aubry ', 'mme de la tour ', //
      'mme la directrice ', 'm. le maire ', 'mmes léa et ', 'mrs ', 'mle ',
      'melle ', 'mm ', 'messieurs ', 'mesdames ', 'Dre ', 'Pre ', 'vve ',
      'sieur ', 'dame ', 'maître ', 'sœur ', 'père ', 'frère ', 'consorts ',
      'les époux ', 'Présents : mme quorvaux, ', 'PEUX : ', 'quorvaux ',
      'Mme\n', '- ',
    ]) {
      for (final suite in const [
        'veux.', 'peux pas venir', 'veux sortir', 'peux PLUS' //
      ]) {
        final texte = '${avant}sophie $suite';
        final r = (await Ecluse.redact(texte)).maskedText;
        final verbe = suite.substring(0, 4);
        final temoin =
            (await Ecluse.redact('${avant}sophie $verbe martin')).maskedText;
        // Comme avant la règle : le verbe n'est rendu lisible que s'il l'était.
        if (r.contains(verbe) && !temoin.contains(verbe)) {
          fautes.add('$texte -> $r');
        }
      }
    }
    expect(fautes, isEmpty);
  });

  test('en début de ligne au milieu d’un texte, le verbe reste lisible',
      () async {
    for (final texte in const [
      'bonjour,\ngauthier veux sortir',
      'vu ce matin.\r\n  gauthier veux sortir',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, contains(' veux sortir'),
          reason: texte);
    }
  });
}
