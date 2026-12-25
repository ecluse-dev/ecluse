import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1143 : un métier écrit entre la tournure et le patronyme (« VEUVE
/// AGRICULTEUR X ») laissait X partir en clair. Tous les noms sont inventés.
void main() {
  Future<String> masque(String texte, {Dossier? dossier}) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const debuts = ['ZAVR', 'QUORV', 'BREL', 'DROUV', 'KERM', 'VASTR', 'PLOUV'];
  const fins = ['ILLEC', 'AUX', 'ANDON', 'IGNOT', 'ELOUP'];
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f',
  ];
  const metiers = [
    'AGRICULTEUR', 'BANQUIER', 'FLEURISTE', 'CHAUFFEUR', 'ARCHITECTE', //
    'ÉTUDIANT', 'MENUISIER', 'BOUCHER', 'INFIRMIER', 'RETRAITÉ',
  ];

  /// Textes en clair parmi 200 : un nom et un métier différents à chaque fois.
  Future<int> enClair(List<String> formes) async {
    var fuites = 0;
    for (var i = 0; i < 200; i++) {
      final nom = noms[i % noms.length];
      final texte = formes[i % formes.length]
          .replaceFirst('{m}', metiers[(i ~/ 3) % metiers.length])
          .replaceFirst('{n}', nom);
      if ((await masque(texte)).contains(nom)) fuites++;
    }
    return fuites;
  }

  test('« VEUVE métier NOM » : 10 % en clair au plus', () async {
    final fuites = await enClair([
      'VEUVE {m} {n}.',
      'MME ROBERTE VEUVE {m} {n}',
      'ÉPOUSE {m} {n} PASSE CE JOUR.',
      'VEUVE {m} {n} APPELLE.',
      'NÉE {m} {n}, VUE HIER.',
    ]);
    expect(fuites, lessThanOrEqualTo(20));
  });

  test('« NÉE métier, NOM » : 10 % en clair au plus', () async {
    final fuites = await enClair([
      'NÉE {m}, {n}.',
      'MME QUORBAL NÉE {m}, {n}.',
      'VEUVE {m}, {n} APPELLE.',
      'MR KERBAL, VEUVE {m}, {n}, PRÉSENT.',
      'ÉPOUSE {m}, {n}',
    ]);
    expect(fuites, lessThanOrEqualTo(20));
  });

  test('« SA SŒUR métier⏎NÉE NOM » : 10 % en clair au plus', () async {
    final fuites = await enClair([
      'SA SŒUR {m}\nNÉE {n}.',
      'SA FEMME {m},\nNÉE {n}',
      'SA FILLE {m}\r\nÉPOUSE {n}.',
      'SA SŒUR {m}\n  NÉE {n} APPELLE.',
      'SA SŒUR {m} NÉE {n}.',
    ]);
    expect(fuites, lessThanOrEqualTo(20));
  });

  test('particule, nom composé et deux mots : rien en clair', () async {
    for (final nom in [
      'LE ZAVRILLEC',
      'VAN DER QUORVAUX',
      "D'ANDRELOUP",
      'BRELARD-QUORVAUX',
      'ZAVRILLEC QUORVAUX',
    ]) {
      for (final t in ['VEUVE BANQUIER $nom.', 'NÉE FLEURISTE, $nom.']) {
        final sortie = await masque(t);
        for (final mot in nom.split(RegExp("[ '-]"))) {
          if (mot.length > 3) expect(sortie, isNot(contains(mot)), reason: t);
        }
      }
    }
  });

  test('le nom est repris dans la pièce suivante, la négation reste', () async {
    final dossier = Dossier();
    await masque('VEUVE AGRICULTEUR ZAVRILLEC.', dossier: dossier);
    final suite = await masque('ZAVRILLEC PASSE. Il ne faut pas la lever.',
        dossier: dossier);
    expect(suite, isNot(contains('ZAVRILLEC')));
    expect(suite, contains('Il ne faut pas la lever.'));
  });

  test('témoins : le mot derrière le métier reste lisible, au plus 10 %',
      () async {
    const suites = [
      'RETRAITÉ', 'DEPUIS MARS', 'BIO', 'ROUTIER', 'À DOMICILE', //
      'TRÈS PRÉSENT', 'DISPONIBLE LE SOIR', 'EN ARRÊT', 'PASSIONNÉE',
      'INQUIET POUR ELLE', 'JOIGNABLE DEMAIN', 'CE JOUR', 'EN ACTIVITÉ',
      'SALARIÉ', 'SAISONNIER', 'INDÉPENDANT', 'BÉNÉVOLE', 'VIT SEUL',
      'ABSENT', 'MUTÉ À LYON',
    ];
    var total = 0;
    var masques = 0;
    for (final s in suites) {
      for (final t in [
        'SON FILS AGRICULTEUR $s.',
        'SA SŒUR FLEURISTE, $s.',
        'VEUVE BANQUIER $s.',
      ]) {
        total++;
        if (await masque(t) != t) masques++;
      }
    }
    for (final s in ['FRANCILIEN', 'BOVIN', 'URBAIN', 'DE MÉTIER']) {
      final t = 'SON FILS AGRICULTEUR $s.';
      expect(await masque(t), t);
    }
    print('témoins métier + suite masqués : $masques / $total');
    expect(masques, lessThanOrEqualTo(total ~/ 10));
  });
}
