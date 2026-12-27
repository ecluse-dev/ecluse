/// P2-1517 : un mot de passe écrit en code en ligne avec un blanc n'était masqué
/// que jusqu'à ce blanc. Valeurs inventées.
library;

import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  for (final (cas, avant, apres) in [
    ('blanc', 'Mot de passe : `Qz cd ef`', 'Mot de passe : `[SECRET_1]`'),
    (
      'guillemet échappé',
      r'Mot de passe : `Qz\"<1; vx`',
      'Mot de passe : `[SECRET_1]`'
    ),
    ('suite de phrase', 'Mdp : `Qz cd` puis merci.', 'puis merci.'),
    ('libellé en gras', '**Mot de passe :** `Qz cd ef`', '`[SECRET_1]`'),
    ('libellé en code', '`Mot de passe` : `Qz cd`', '`[SECRET_1]`'),
    ('deux marques', 'Mot de passe : ``Qz ` cd``', '``[SECRET_1]``'),
    ('blancs au bord', 'Mot de passe : ` Qz cd `', '`[SECRET_1]`'),
    ('affectation', 'PASSWORD=`Qz cd`', 'PASSWORD=`[SECRET_1]`'),
  ]) {
    test('$cas : rien en clair', () async {
      final masque = await _masque(avant);
      expect(masque, contains(apres));
      for (final reste in ['Qz', 'cd', 'vx', 'ef']) {
        expect(masque, isNot(contains(reste)));
      }
    });
  }

  test('la valeur revient telle quelle avec les secrets restaurés', () async {
    const texte = 'Mot de passe : `Qz cd ef`';
    final r = await Ecluse.redact(texte, restoreSecrets: true);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('200 codes Markdown sans libellé : inchangés', () async {
    final hasard = Random(1517);
    const commandes = [
      'dart test -j 2',
      'git push origin main',
      'melos run analyze',
      'ls -la /srv/data',
      'SELECT * FROM rangees',
      'flex: 1 1 auto',
      'if (a == b) return;',
      'npm install --save',
    ];
    const phrases = [
      'Lancer `%` avant la réunion.',
      'La commande est `%`.',
      '- `%` : à faire',
      'Voir ``%`` dans le script.',
      'Puis ```%``` et relire.',
    ];
    for (var i = 0; i < 200; i++) {
      final texte = phrases[i % phrases.length]
          .replaceFirst('%', commandes[hasard.nextInt(commandes.length)]);
      expect(await _masque(texte), texte, reason: '$i');
    }
  });

  test('beaucoup de codes sur un texte long : coût borné', () async {
    final chrono = Stopwatch()..start();
    await _masque('`a b` ' * 3000);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 30)));
  });

  test('beaucoup de mots de passe en code : coût borné', () async {
    final chrono = Stopwatch()..start();
    final masque = await _masque('Mot de passe : `Qz cd`\n' * 1500);
    expect(masque, isNot(contains('Qz')));
    expect(chrono.elapsed, lessThan(const Duration(seconds: 60)));
  });
}
