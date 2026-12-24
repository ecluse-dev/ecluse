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
}
