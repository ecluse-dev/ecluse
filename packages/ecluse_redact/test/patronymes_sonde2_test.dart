import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-427, reprise 2 après le second passage de la sonde sur #769 : 31
/// régressions nouvelles. Textes synthétiques. Chemin mesuré : `Ecluse.redact`
/// puis `Ecluse.restore`.
///
/// 1. voie abrégée (avec point ou non) derrière un prénom composé : le nom ne
///    l'avale pas, le prénom part ;
/// 2. « DE x » après une commune « PIERRE DE … » : masqué sur `main`, il le
///    reste (décision 59 : on ne libère pas un masquage de `main`) ;
/// 3. particule d'une seconde mention dans le même jeton que le nom.
void main() {
  // (texte, mots qui ne doivent pas rester en clair)
  final cas = <(String, List<String>)>[
    for (final c in ['Jean Pierre', 'Anne Marie'])
      for (final v in [
        'R. des Lilas',
        'Imp. du Moulin',
        'All. des Pins',
        'Pl. du Marché',
        'Sq. Carnot',
        'Crs Victor Hugo',
        'Chem. des Vignes',
        'Lot. Les Pins',
        'Res. Les Tilleuls',
        'Fg Saint Martin',
        'Lieu-dit Les Vernes',
        'Bd. Foch',
        'Av. Foch',
        'Rte de Gray',
        'Fbg Saint Martin',
        'IMP. DU MOULIN',
        'imp. du Moulin',
        'Ch. des Vignes',
      ])
        for (final sep in [' ', ', ', '\n'])
          ('$c $v${sep == ' ' ? ' ' : sep}70000 Vesoul', c.split(' ')),
    // « DE x » après une commune : masqué sur main, masqué ici.
    ('71774 PIERRE DE BRESSE CEDEX 3\nMERCI DE FABRE.', ['FABRE']),
    ('71270 PIERRE DE BRESSE\nMERCI DE FABRE.', ['FABRE']),
    ('71774 PIERRE DE BRESSE CEDEX 3\nAVIS DE COSTA.', ['COSTA']),
    ('71774 PIERRE DE BRESSE CEDEX 3\nDE FABRE', ['FABRE']),
    ('71774 PIERRE DE BRESSE CEDEX 3 MERCI DE FABRE.', ['FABRE']),
    ('Jean MARTIN\n71774 PIERRE DE BRESSE CEDEX 3\nMERCI DE FABRE.', ['FABRE']),
    ('71774 PIERRE DE BRESSE CEDEX 3\nMERCI DE DE FABRE.', ['FABRE']),
    ('71774 PIERRE DE BRESSE CEDEX 3\nMERCI DE LE GALL.', ['GALL']),
    // Particule d'une seconde mention.
    ('Claire LE GALL est venue. LE GALL, Pierre est suivi.', ['GALL', 'LE ']),
    ('Claire DE FABRE est venue. De Fabre est revenue.', ['Fabre']),
    ('Claire LE GALL est venue. Le Gall est revenue.', ['Gall']),
    ('Claire DU PONT est venue. Du Pont est revenue.', ['Pont']),
    ('Claire VAN DER BERG est venue. Van Der Berg est revenue.', ['Berg']),
    ('Claire DE LA ROCHE est venue. De La Roche est revenue.', ['Roche']),
  ];

  for (final (texte, mots) in cas) {
    test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final m in mots) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // La particule et le nom forment un seul jeton.
  for (final t in [
    'Claire DE FABRE est venue. De Fabre est revenue.',
    'Claire LE GALL est venue. Le Gall est revenue.',
    'Claire DU PONT est venue. Du Pont est revenue.',
    'Claire LE GALL est venue. LE GALL, Pierre est suivi.',
  ]) {
    test('un seul jeton : $t', () async {
      final r = await Ecluse.redact(t);
      final fin = r.maskedText.split('venue. ').last;
      for (final particule in ['De ', 'Le ', 'Du ', 'Van ', 'LE ', 'La ']) {
        expect(fin, isNot(contains(particule)), reason: r.maskedText);
      }
    });
  }
}
