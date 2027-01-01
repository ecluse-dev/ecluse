import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1415 : « Référent : X » au-dessus de « Tél. : », « Portable : » ou
/// « Mail : » restait en clair ; « Téléphone : » et « Courriel : » prouvaient
/// déjà le bloc. Données synthétiques.
void main() {
  const debuts = [
    'Quor', 'Zel', 'Dru', 'Pen', 'Har', 'Vau', 'Mir', 'Olg', 'Tas', 'Bram', //
  ];
  const fins = [
    'vaux', 'mande', 'tande', 'voreau', 'zuzzi', 'quiet', 'vande', 'riquet', //
    'quoreau', 'muzzi',
  ];
  // 100 noms inventés, en casse naturelle puis en capitales : 200 valeurs.
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f',
    for (final d in debuts)
      for (final f in fins) '$d$f'.toUpperCase(),
  ];
  const lignes = [
    'Tél. : 03 81 00 00 00',
    'Tél : 03 81 00 00 00',
    'Portable : 06 39 98 00 00',
    'Mail : contact@exemple.fr',
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  for (final role in const ['Référent', 'Contact']) {
    for (final ligne in lignes) {
      test('$role au-dessus de « $ligne » : 200 noms masqués', () async {
        var clairs = 0;
        for (final nom in noms) {
          final sortie = await masque('$role : $nom\n$ligne');
          if (sortie.contains(nom)) clairs++;
          expect(sortie, startsWith('$role : '));
        }
        expect(clairs, 0);
      });
    }
  }

  test('sans la forme annoncée, rien n\'est prouvé', () async {
    for (final ligne in const [
      'Tél. : voir accueil',
      'Portable : en panne',
      'Mail : envoyé hier',
    ]) {
      expect(await masque('Référent : Quorvaux\n$ligne'), contains('Quorvaux'),
          reason: ligne);
    }
  });

  test('« Tél », « Portable », « Mail » patronymes d\'un tableau : masqués',
      () async {
    for (final patronyme in const ['Tél', 'Portable', 'Mail']) {
      final sortie = await masque(
          'Nom;Ville\nQuorvaux;Dole\n$patronyme;Arbois\nZelmande;Salins');
      expect(sortie, isNot(contains('\n$patronyme;')));
      expect(sortie, contains(';Arbois'));
    }
  });
}
