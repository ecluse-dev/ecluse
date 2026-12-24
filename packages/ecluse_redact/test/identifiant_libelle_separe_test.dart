import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1078 : un numéro que quelques mots séparent de son libellé. Valeurs
/// fabriquées, graine fixe.
void main() {
  final alea = Random(1078);
  String chiffres(int n) =>
      '${1 + alea.nextInt(8)}${List.generate(n - 1, (_) => alea.nextInt(10)).join()}';

  final libelles = <String, String Function()>{
    'numéro de passeport': () => 'X${chiffres(8)}',
    'numéro de compte': () => '00${chiffres(9)}',
    'numéro de routage': () => '0${chiffres(8)}',
    'numéro de client': () => chiffres(7),
    'matricule': () => chiffres(6),
  };
  final tournures = <String Function(String, String)>[
    (l, v) => 'Le $l associé à cette demande est le $v.',
    (l, v) => 'Son $l, communiqué hier au guichet, est $v.',
    (l, v) => '$l indiqué sur le formulaire reçu : $v',
    (l, v) => 'Le $l ($v) est joint.',
    (l, v) => 'Voici le $l retenu pour la suite : $v.',
    (l, v) => 'Le $l de M. Quorvaux est le $v.',
  ];

  for (final MapEntry(key: l, value: valeur) in libelles.entries) {
    test('$l : 5 % en clair au plus, 6 tournures × 50 valeurs', () async {
      var clairs = 0;
      for (var i = 0; i < 300; i++) {
        final v = valeur();
        final t = tournures[i % 6](l, v);
        final r = await Ecluse.redact(t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
        if (r.maskedText.contains(v)) clairs++;
      }
      expect(clairs, lessThanOrEqualTo(15));
    });
  }

  test('« sécurité sociale (…) » : neuf chiffres au moins', () async {
    var clairs = 0;
    for (var i = 0; i < 50; i++) {
      final v = '${chiffres(3)}-${chiffres(2)}-${chiffres(4)}';
      final t = 'Sa sécurité sociale ($v) figure au dossier.';
      if ((await Ecluse.redact(t)).maskedText.contains(v)) clairs++;
    }
    expect(clairs, 0);
    const court = 'La caisse de sécurité sociale (code 390001) a répondu.';
    expect((await Ecluse.redact(court)).maskedText, court);
  });

  test('ce qui est dans l’intervalle ou après garde son type', () async {
    for (final (t, attendu) in const [
      (
        'Le numéro de compte de Mme Perrin est le 00412345678.',
        'Le numéro de compte de [NOM_1] est le [IDENTIFIANT_1].'
      ),
      (
        'Le numéro de client à rappeler est le 06 12 34 56 78.',
        'Le numéro de client à rappeler est le [TELEPHONE_1].'
      ),
    ]) {
      expect((await Ecluse.redact(t)).maskedText, attendu);
    }
  });

  test('un libellé écarté ne cache pas celui qui le suit', () async {
    const t = 'Un solde au compte bancaire, le matricule est 882134.';
    expect((await Ecluse.redact(t)).maskedText,
        'Un solde au compte bancaire, le matricule est [IDENTIFIANT_1].');
  });

  test('200 témoins : 5 % au plus', () async {
    final formes = <String Function(int)>[
      (n) => 'Le numéro de dossier suivi par le service est le $n.',
      (n) => 'Le numéro de compte rendu de la réunion est le $n.',
      (n) => 'Le numéro de passeport sera demandé avant le : 12/03/202$n.',
      (n) => 'Le matricule attribué au bureau du fond est le $n.',
      (n) => 'Le solde du compte bancaire au 31 décembre : ${n}25000',
      (n) => 'Le total viré sur le compte bancaire est : ${n}48000',
      (n) => 'Le numéro de client est demandé. La facture est ${n}4458123.',
      (n) => 'Le numéro de routage sera connu en : 202$n',
      (n) => 'Le matricule à saisir avant la réunion est : ${n}4h30',
      (n) => 'Le numéro de compte à créditer vaut bien : ${n}250,00 €',
    ];
    var masques = 0;
    for (var i = 0; i < 200; i++) {
      final t = formes[i % formes.length](1 + i % 8);
      if ((await Ecluse.redact(t)).maskedText != t) masques++;
    }
    expect(masques, lessThanOrEqualTo(10));
  });

  // P2-1087 : la valeur admise à distance est celle de la lecture directe,
  // préfixe de lettres, trait d’union, « _ » et point compris.
  final formesAPrefixe = <String Function()>[
    () => 'CL-${chiffres(6)}',
    () => 'MAT-${chiffres(5)}',
    () => 'MDN_${chiffres(4)}',
    () => 'RH.${chiffres(5)}',
    () => 'X-${chiffres(7)}',
    () => 'c-${chiffres(5)}-ab',
  ];
  for (final l in const [
    'numéro de client',
    'numéro de salarié',
    'matricule',
    'matricule du salarié',
    'identifiant du client',
  ]) {
    test('$l : valeurs à préfixe, 5 % en clair au plus', () async {
      final courtes = <String Function(String, String)>[
        (l, v) => 'Le $l retenu est le $v.',
        (l, v) => 'Son $l, communiqué hier, est $v.',
        (l, v) => '$l indiqué sur le formulaire : $v',
        (l, v) => 'Le $l ($v) est joint.',
        (l, v) => 'Voici le $l retenu : $v.',
        (l, v) => 'Le $l de M. Quorvaux est le $v.',
      ];
      var clairs = 0;
      for (var i = 0; i < 300; i++) {
        final v = formesAPrefixe[(i ~/ 6) % 6]();
        final t = courtes[i % 6](l, v);
        final r = await Ecluse.redact(t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
        if (r.maskedText.contains(v)) clairs++;
      }
      expect(clairs, lessThanOrEqualTo(15));
    });
  }

  test('la seconde passe n’enlève rien à la première', () async {
    // La forme à préfixe, lue la première, ne doit pas arrêter l’intervalle.
    const t = 'Le matricule est la page-2, soit : 882134.';
    expect((await Ecluse.redact(t)).maskedText, isNot(contains('882134')));
  });

  // P2-1097 (règle 2 de P2-1087) : un montant ou une quantité derrière un libellé éloigné
  // reste lisible. Famille de témoins relevée par la sonde de #1650.
  test('montants et quantités : 2 sur 12 au plus', () async {
    const temoins = [
      'Le déficit de la sécurité sociale est : 18000000000',
      'La sécurité sociale compte désormais (175 000 000) feuilles.',
      'Le numéro de client figure sur les factures, soit : 125000 exemplaires',
      'Le matricule est demandé aux agents (1500 personnes).',
      'Le passeport est délivré chaque année à (250000) personnes.',
      'Le compte bancaire présente un découvert de : 125000',
      'account history shows transactions: 125000',
      'Le compte bancaire contient à ce jour : 125000',
      'Le matricule est attribué à environ (350 agents).',
      'Le permis de conduire est détenu par la population suivante : '
          '38 000 000',
      'Le numéro de client est connu, le total est : 48250',
    ];
    var masques = 0;
    for (final t in temoins) {
      if ((await Ecluse.redact(t)).maskedText != t) masques++;
    }
    expect(masques, lessThanOrEqualTo(2));
  });

  test('le douzième témoin : seul le détecteur FINESS y touche', () async {
    const t = 'Le budget de la sécurité sociale est : 662 000 000 000 euros';
    expect((await Ecluse.redact(t)).maskedText,
        'Le budget de la sécurité sociale est : 662 [FINESS_1] euros');
  });

  test('un numéro suivi d’un mot qui n’est pas une chose reste masqué',
      () async {
    var clairs = 0;
    for (var i = 0; i < 200; i++) {
      final v = chiffres(7 + i % 3);
      final t = [
        'Le numéro de client est le $v depuis mars.',
        'Le numéro de client est le $v, factures jointes.',
        'Le matricule du salarié est le $v mais il change.',
        'Le numéro de client ($v) factures impayées à part.',
        'Le numéro de compte du client au solde débiteur est le $v.',
        'Pour le solde de tout compte, son matricule est $v.',
        'Le matricule est le $v. Jours de repos compris.',
        'Le numéro de passeport est le $v dossiersuite.',
        'Le numéro de compte du client est le 4$v EUR.',
        'Le numéro de client est le 4$v dossiers compris.',
      ][i % 10];
      if ((await Ecluse.redact(t)).maskedText.contains(v)) clairs++;
    }
    expect(clairs, 0);
  });
}
