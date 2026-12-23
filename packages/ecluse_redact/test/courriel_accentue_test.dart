import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1002 : la partie locale d'une adresse porte des lettres accentuées,
/// composées ou décomposées. Le motif limité à l'ASCII la coupait à la
/// première d'entre elles. Toutes les adresses sont inventées.
void main() {
  const detector = EmailDetector();

  /// 200 parties locales : 10 débuts × 5 fins × 4 liaisons.
  final locales = [
    for (final debut in [
      'hélène', 'élodie', 'françois', 'noël', 'zoé', //
      'maël', 'aurèle', 'côme', 'øyvind', 'łucja',
    ])
      for (final fin in ['quorvaux', 'bréval', 'müller', 'peña', 'vé'])
        for (final liaison in ['.', '_', '-', '']) '$debut$liaison$fin',
  ];

  /// Écriture décomposée (NFD) des lettres accentuées employées ci-dessus.
  String decompose(String s) => s
      .replaceAll('é', 'e\u0301')
      .replaceAll('è', 'e\u0300')
      .replaceAll('ë', 'e\u0308')
      .replaceAll('ç', 'c\u0327')
      .replaceAll('ô', 'o\u0302')
      .replaceAll('ü', 'u\u0308')
      .replaceAll('ñ', 'n\u0303');

  List<String> lues(String texte) =>
      [for (final e in detector.detect(texte)) e.value];

  for (final (forme, ecrire) in [
    ('composés', (String s) => s),
    ('décomposés', decompose),
  ]) {
    test('200 parties locales, accents $forme : adresse entière', () {
      expect(locales.toSet(), hasLength(200));
      final manquees = <int>[];
      for (var i = 0; i < locales.length; i++) {
        final adresse = '${ecrire(locales[i])}@exemple.fr';
        final lu = lues('Écrire à $adresse avant midi.');
        if (lu.length != 1 || lu.single != adresse) manquees.add(i);
      }
      expect(manquees, isEmpty);
    });

    test('accents $forme : le sas masque tout et restaure à l\'identique',
        () async {
      final adresse = '${ecrire('hélène.quorvaux')}@exemple.fr';
      final texte = 'Le courriel est $adresse, merci.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('exemple.fr')));
      expect(r.maskedText, isNot(contains('quorvaux')));
      expect(r.maskedText, isNot(contains(ecrire('hélè'))));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test(
      '« mailto: », ponctuation collée et mot précédent restent hors de '
      'l\'adresse', () {
    const adresse = 'hélène.quorvaux@exemple.fr';
    for (final (avant, apres) in [
      ('mailto:', ''),
      ('<', '>'),
      ('(', ')'),
      ('« ', ' »'),
      ('Courriel :', '.'),
      ('L’adresse de l’aînée, ', ';'),
      ('déjà écrit à\u00A0', ','),
      ('été\t', '…'),
    ]) {
      expect(lues('$avant$adresse$apres'), [adresse]);
    }
  });

  test('adresse accentuée coupée par une fin de ligne', () {
    for (final forme in [
      'hélène.quorvaux@exem\nple.fr',
      'hélène.quor\nvaux@exemple.fr',
      'hélène.\nquorvaux@exemple.fr',
      'hélène\n.quorvaux@exemple.fr',
      'hélène.quorvaux\n@exemple.fr',
    ]) {
      expect(lues('Adresse : $forme\nMerci.'), [forme]);
    }
  });

  test('une ligne qui finit par un mot accentué n\'est pas aspirée', () {
    for (final mot in ['journée', 'réalisé', 'été', 'côté', 'prévenu à côté']) {
      final lu = lues('Fin de la $mot\nzelie.quorvaux@exemple.fr');
      expect(lu, ['zelie.quorvaux@exemple.fr']);
    }
  });

  test('intitulé accentué et boîte nominative accentuée : rien d\'aspiré', () {
    for (final (avant, adresse) in [
      ('Mél', 'zelie.quorvaux@exemple.fr'),
      ('service', 'hélène.quorvaux@exemple.fr'),
      ('journée.', 'hélène.quorvaux@exemple.fr'),
    ]) {
      expect(lues('$avant\n$adresse'), [adresse]);
    }
  });

  test('coût borné sur une longue suite de lettres accentuées', () {
    final texte = '${'é' * 200000} @';
    final chrono = Stopwatch()..start();
    expect(detector.detect(texte), isEmpty);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 10)));
  });
}
