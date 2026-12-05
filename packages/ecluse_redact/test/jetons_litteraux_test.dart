import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Un texte qui contient déjà un jeton (`[NOM_1]`) ne doit pas être
/// confondu avec un jeton généré : sinon la restauration réinjecte la valeur
/// d'une personne à la place du texte d'origine.
void main() {
  Future<void> aller(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'aller-retour de "$texte" (masqué : ${r.maskedText})');
  }

  test('jeton littéral de même type', () async {
    const texte = 'Voir [NOM_1] et M. Jean Dupont.';
    final r = await Ecluse.redact(texte);
    // Le littéral est masqué par un jeton neuf (P2-400, reprise 1).
    expect(r.maskedText, 'Voir [LITTERAL_1] et [NOM_1].');
    expect(r.mapping['[LITTERAL_1]'], '[NOM_1]');
    await aller(texte);
  });

  test('jeton littéral d\'un autre type', () async {
    await aller('Email: [EMAIL_1] puis jean.dupont@example.fr');
  });

  test('jeton littéral déformé (casse, espaces)', () async {
    await aller('Voir [ nom_1 ] et M. Jean Dupont.');
  });

  test('jetons littéraux 1 et 2 : numérotation inchangée', () async {
    const texte = '[NOM_1] [NOM_2] M. Jean Dupont et Mme Alice Martin';
    final r = await Ecluse.redact(texte);
    // Les littéraux ne décalent plus la numérotation des jetons émis.
    expect(r.mapping.jetons.toSet(),
        {'[LITTERAL_1]', '[LITTERAL_2]', '[NOM_1]', '[NOM_2]'});
    await aller(texte);
  });

  test('sans jeton littéral, la numérotation ne change pas', () async {
    final r = await Ecluse.redact('M. Jean Dupont et Mme Alice Martin');
    expect(r.mapping.jetons.toSet(), {'[NOM_1]', '[NOM_2]'});
  });
}
