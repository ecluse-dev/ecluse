import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-811 (décision 214, spec `agent/specs/P2-801.md`) : une suite dictée
/// qu'aucune lecture ne valide (NIR ou IBAN au mot perdu ou à la clé fausse)
/// est masquée par un jeton « identifiant », et l'avertissement reste.
///
/// Pourquoi : elle partait en clair, signalée seulement. Un identifiant
/// abîmé reste une fuite (principe 0). Textes synthétiques, aucun
/// identifiant réel.
void main() {
  // Neuf mots-nombres qu'aucune clé ne valide.
  const suite = 'six zéro cinq six un six sept six sept';

  List<DetectedEntity> abimees(RedactResult r) => [
        for (final e in r.entities)
          if (e.type == EntityType.identifiant) e
      ];

  String avertissement(RedactResult r, String debut) =>
      r.warnings.singleWhere((m) => m.startsWith(debut));

  Future<void> restaure(String t, RedactResult r) async =>
      expect(Ecluse.restore(r.maskedText, r.mapping), t, reason: t);

  test('suite non reconnue : masquée en entier, avertissement gardé', () async {
    const t = 'Le tarif est de $suite.';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, 'Le tarif est de [IDENTIFIANT_1].');
    expect(abimees(r).single.value, suite);
    expect(abimees(r).single.confidence, 0.3);
    final m = avertissement(r, 'nombre dicté non reconnu');
    expect(m, contains('masqué'));
    expect(m, contains('à vérifier (1 passage, position 16)'));
    await restaure(t, r);
  });

  test('« fr » juste devant la suite est masqué avec elle', () async {
    for (final fr in ['fr ', 'FR ', 'Fr-']) {
      final t = 'virement sur $fr$suite avant jeudi';
      final r = await Ecluse.redact(t);
      expect(r.maskedText, 'virement sur [IDENTIFIANT_1] avant jeudi');
      await restaure(t, r);
    }
    // « fr » en fin de mot n'est pas le pays.
    final r = await Ecluse.redact('le coffr $suite');
    expect(r.maskedText, 'le coffr [IDENTIFIANT_1]');
  });

  test('derrière « code », « digicode », « mot de passe » : masquée (D3)',
      () async {
    for (final avant in [
      'Le code du portail est ',
      'Le digicode de la grille est ',
      'Le mot de passe provisoire est ',
    ]) {
      final t = '$avant$suite.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText, '$avant[IDENTIFIANT_1].');
      expect(
          avertissement(r, "suite de nombres dictés précédée d'un mot comme"),
          allOf(contains('masquée'), isNot(contains('non masquée')),
              contains('à vérifier')));
      await restaure(t, r);
    }
  });

  test('moins de neuf mots : ni masquée ni signalée, comme avant', () async {
    const t = 'un deux trois quatre cinq six sept huit';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, t);
    expect(r.warnings.where((m) => m.contains('dicté')), isEmpty);
  });

  test('deux suites : deux jetons, un avertissement avec le compte', () async {
    const autre = 'neuf un neuf deux neuf trois neuf quatre zéro';
    const t = 'D\'abord $suite. Puis $autre. Encore $suite.';
    final r = await Ecluse.redact(t);
    expect(
        r.maskedText,
        'D\'abord [IDENTIFIANT_1]. Puis [IDENTIFIANT_2]. '
        'Encore [IDENTIFIANT_1].');
    expect(
        avertissement(r, 'nombre dicté non reconnu'), contains('3 passages'));
    await restaure(t, r);
  });

  test('l\'avertissement ne contient aucun mot de la suite', () async {
    for (final t in ['Le tarif est de $suite.', 'Le code est $suite.']) {
      final r = await Ecluse.redact(t);
      for (final m in r.warnings) {
        for (final mot in ['six', 'zéro', 'cinq', 'sept']) {
          expect(m.toLowerCase(), isNot(contains(mot)));
        }
      }
    }
  });

  // Les voisins d'une suite gardent leur entité, leur type et leurs bornes :
  // un prototype de P2-801 qui fusionnait les entités contiguës faisait
  // disparaître une adresse écrite juste après un NIR.
  test('les entités voisines ne sont ni élargies, ni coupées, ni retypées',
      () async {
    for (final (valeur, type) in [
      ('Mme Odile ZORGLUB', EntityType.nom),
      ('odile.zorglub@exemple.fr', EntityType.email),
      ('12 rue des Lilas, 25000 Besançon', EntityType.adresse),
      ('06 00 00 00 01', EntityType.telephone),
    ]) {
      for (final t in ['$valeur, $suite', '$suite, $valeur']) {
        final r = await Ecluse.redact(t);
        expect([
          for (final e in r.entities)
            if (e.type == type) e.value
        ], [
          valeur
        ], reason: t);
        // « …, 12 » : la virgule qui joint la suite au nombre suivant peut
        // rester avec elle.
        expect(abimees(r).single.value, anyOf(suite, '$suite,'), reason: t);
        await restaure(t, r);
      }
    }
  });

  // Sans virgule, le nom déborde déjà sur « six », repris ensuite comme
  // patronyme : la suite est masquée en morceaux, rien n'en reste.
  test('nom collé à la suite : aucun mot de la suite en clair', () async {
    const t = 'Mme Odile ZORGLUB $suite';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, matches(RegExp(r'^(?:\[[A-Z]+_[\d.]+\] ?)+$')));
    await restaure(t, r);
  });

  test('entité posée sur une partie de la suite : seul le reste est ajouté',
      () async {
    // Cas de P2-281 : une entité `iban` couvre le début seulement.
    const t = 'l iban fr vingt-trois soixante-dix-sept trente-cinq quarante et '
        'un onze o huit vingt-cinq treize quarante et un vingt-cinq '
        'vingt-huit six cent zéro a été refusé par la banque clé invalide';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, startsWith('l iban ['));
    expect(r.maskedText, endsWith('] a été refusé par la banque clé invalide'));
    expect(
        RegExp(r'[a-zé]')
            .hasMatch(r.maskedText.substring(7, r.maskedText.indexOf('] a'))),
        isFalse);
    expect(r.warnings.any((m) => m.startsWith('nombre dicté non reconnu')),
        isTrue);
    await restaure(t, r);
  });

  test('un identifiant dicté valide garde son type, sans avertissement',
      () async {
    const t = 'nir un huit six zéro cinq sept cinq un deux trois quatre cinq '
        'six deux quatre';
    final r = await Ecluse.redact(t);
    expect(abimees(r), isEmpty);
    expect(r.entities.single.type, EntityType.nir);
    expect(r.warnings.any((m) => m.contains('dicté')), isFalse);
  });

  test('detect rend les mêmes entités que redact', () async {
    const t = 'Le code est $suite.';
    final r = await Ecluse.redact(t);
    final d = await Ecluse.detect(t);
    expect([for (final e in d) (e.type, e.start, e.end)],
        [for (final e in r.entities) (e.type, e.start, e.end)]);
  });

  test('masquage refusé dans l\'aperçu : l\'avertissement le dit', () async {
    for (final (t, debut, clair) in [
      (
        'Le tarif est de $suite.',
        'nombre dicté non reconnu',
        'relire avant envoi'
      ),
      (
        'Le code est $suite.',
        "suite de nombres dictés précédée d'un mot comme",
        'non masquée'
      ),
    ]) {
      final p = await Apercu.propose(t);
      final r = await Apercu.applique(p, const DecisionApercu(refusees: {0}),
          texteAEnvoyer: t);
      expect(r.maskedText, t);
      expect(avertissement(r, debut), contains(clair));
    }
  });

  test('détecteurs de l\'application : rien d\'ajouté, avertissement d\'avant',
      () async {
    const t = 'Le tarif est de $suite.';
    final r = await Ecluse.redact(t, detectors: const []);
    expect(r.maskedText, t);
    expect(avertissement(r, 'nombre dicté non reconnu'),
        contains('relire avant envoi'));
  });
}
