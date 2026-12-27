import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1322 : « M. X⇥Infirmière ». Noms inventés.
void main() {
  const fonctions = [
    'Infirmière', 'Aide-soignante', 'Psychologue', 'Directeur', 'Secrétaire', //
    'Comptable', 'Stagiaire', 'Animatrice', 'Sage-femme', 'INFIRMIÈRE',
  ];
  const noms = [
    'M. Quorvaux',
    'Mme Claire Brissolet',
    'Dr Zelgof',
    'Quorvaux Claire',
  ];

  test('la fonction reste lisible, le nom masqué', () async {
    for (final f in fonctions) {
      for (final n in noms) {
        for (final texte in ['$n\t$f', 'Nom\tFonction\n$n\t$f\n']) {
          final r = (await Ecluse.redact(texte)).maskedText;
          expect(r, contains('\t$f'), reason: texte);
          expect(r, isNot(contains(n.split(' ').last)), reason: texte);
        }
      }
    }
  });

  test('un nom coupé par une tabulation reste entier', () async {
    for (final (texte, secret) in [
      ('Mme Claire\tDurand', 'Durand'),
      ('M. Jean\tMaire', 'Maire'),
      ('M. Jean\tInfirmière\tQuorvaux', 'Jean'),
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, isNot(contains(secret)),
          reason: texte);
    }
  });
}
