import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-1079 : préfixes publics de clés que rien ne lisait. Toutes les valeurs
/// sont fabriquées avec une graine, jamais de vraies clés ; elles sont
/// assemblées à l'exécution, aucune n'est écrite en entier dans le dépôt.
void main() {
  const majuscules = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  const chiffres = '0123456789';
  const alnum = '${majuscules}abcdefghijklmnopqrstuvwxyz$chiffres';
  const hexa = '0123456789abcdef';
  final alea = Random(1079);
  String de(String a, int n) =>
      List.generate(n, (_) => a[alea.nextInt(a.length)]).join();

  final formes = <String, String Function()>{
    'Stripe organisation': () => 'sk_org_live_${de(alnum, 40)}',
    'Stripe webhook': () => 'whsec_${de(alnum, 32)}',
    'Slack application': () =>
        'xapp-1-A${de('$majuscules$chiffres', 10)}-${de(chiffres, 13)}-'
        '${de(hexa, 64)}',
    'Slack flux': () => 'xwfp-${de(chiffres, 10)}-${de(alnum, 24)}',
    'Slack rotation': () => 'xoxe.xoxp-1-${de(alnum, 140)}',
    'Slack rafraîchissement': () => 'xoxe-1-${de(alnum, 140)}',
    'Slack webhook': () => 'https://hooks.slack.com/services/'
        'T${de('$majuscules$chiffres', 8)}/B${de('$majuscules$chiffres', 10)}/'
        '${de(alnum, 24)}',
    'Twilio SK': () => 'SK${de(hexa, 32)}',
    'Square sq0atp': () => 'sq0atp-${de('$alnum-_', 22)}',
    'Square sq0csp': () => 'sq0csp-${de('$alnum-_', 43)}',
    'Square EAAA': () => 'EAAA${de('$alnum-_', 60)}',
    'Google GOCSPX': () => 'GOCSPX-${de('$alnum-_', 28)}',
    'Google ya29': () => 'ya29.${de('$alnum-_', 120)}',
  };

  Future<List<DetectedEntity>> lire(String t) =>
      const SecretDetector().detect(NormalizedText.identity(t));

  for (final forme in formes.entries) {
    test('${forme.key} : 50 valeurs, masquées en entier', () async {
      for (var i = 0; i < 50; i++) {
        final valeur = forme.value();
        final texte = 'Voici la valeur $valeur à recopier.';
        final trouve = await lire(texte);
        expect(trouve, hasLength(1), reason: '${forme.key} $i');
        expect(trouve.single.value, valeur, reason: '${forme.key} $i');
      }
    });
  }

  test('témoins : hachages, références, noms de fichier', () async {
    var masques = 0;
    for (var i = 0; i < 200; i++) {
      final temoin = switch (i % 8) {
        0 => 'Commit ${de(hexa, 40)} poussé.',
        1 => 'Empreinte ${de(hexa, 64)}.',
        2 => 'Référence SK-${de(chiffres, 8)}.',
        3 => 'Fichier sq0atp_rapport_${de(chiffres, 6)}.pdf joint.',
        4 => 'Voir xapp-config-${de(chiffres, 4)}.yml.',
        5 => 'Article SK${de(chiffres, 10)} en stock.',
        6 => 'Identifiant AC${de(hexa, 32)} du compte.',
        _ => 'Variable whsec_value à renseigner, ya29.md.',
      };
      if ((await lire(temoin)).isNotEmpty) masques++;
    }
    expect(masques, lessThanOrEqualTo(10));
  });
}
