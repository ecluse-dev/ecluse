import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1810 (spec `agent/specs/P2-1780.md`) : « Colère répétée envers
/// Z. Zelgof » laissait le patronyme en clair.
void main() {
  test('« envers » introduit le nom derrière son initiale', () async {
    for (final nom in [
      'Brinenec', 'Kerlilin', 'Berger', 'Petit', 'Marchand', 'Blanc', //
    ]) {
      for (final t in [
        'Colère répétée envers Z. $nom.',
        'Envers Z. $nom, ton agressif.',
        'Méfiance envers M.-L. $nom ce soir.',
      ]) {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    }
  });

  test('ce qui suit « envers » sans nommer personne reste lisible', () async {
    for (final t in [
      'Agressivité envers A. Personnel soignant.',
      'Respect envers B. Autrui.',
      'Violence envers C. Soignants.',
      'Méfiance envers D. Tous.',
      'Colère envers E. Lui.',
      'Étiquette mise à l’envers B. Peau.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });

  // P2-1847 (fuites anciennes de la sonde de #2512) : capitales, suite de liste
  // derrière un mot écarté, élision.
  test('P2-1847 : capitales, liste après un mot écarté, élision', () async {
    for (final nom in [
      'Brinenec', 'Kerlilin', 'Zelgof', 'Berger', 'Petit', 'Blanc', //
    ]) {
      final maj = nom.toUpperCase();
      for (final (t, n) in [
        ('ENVERS J. $maj, CRIS.', maj),
        ('envers A. Personnel, B. $nom crie.', nom),
        ('Envers A. Personnel soignant et B. $nom.', nom),
        ('ENVERS A. PERSONNEL, B. $maj.', maj),
        ('envers A. Soignants, B. Aidants, C. $nom.', nom),
        ('envers d’A. $nom.', nom),
        ("Colère envers d'A. $nom ce soir.", nom),
        ('ENVERS D’A. $maj.', maj),
      ]) {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains(n)),
            reason: '$t → ${r.maskedText}');
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    }
  });

  test('P2-1847 : groupes et mots courants restent lisibles', () async {
    for (final t in [
      'ENVERS LE PERSONNEL.',
      'ENVERS A. PERSONNEL.',
      'ENVERS A. PERSONNEL SOIGNANT.',
      'ENVERS B. AUTRUI.',
      'ENVERS C. SOIGNANTS.',
      'ENVERS D. TOUS.',
      'ENVERS E. LUI.',
      'ENVERS LES RÉSIDENTS.',
      'envers A. Personnel',
      'envers A. Personnel, B. Soignants et C. Voisins.',
      'Agressivité envers d’A. Personnel soignant.',
      'MISE À L’ENVERS B. PEAU.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });

  test('P2-1847 : un nom double dont la tête est connue reste entier (sonde)',
      () async {
    for (final t in [
      'Zelgof est revenu.\nAGRESSIVITÉ ENVERS J. ZELGOF DORVIK.',
      'AGRESSIVITÉ ENVERS J. BRINENEC QUORVEL.\nM. BRINENEC dort.',
      'M. BERGER dort.\nENVERS A. PERSONNEL, B. BERGER BALZUC.',
      'AGRESSIVITÉ ENVERS J. ZELGOF DORVIK CE SOIR.\nFille : Karim Zelgof.',
    ]) {
      final r = await Ecluse.redact(t);
      for (final n in ['DORVIK', 'QUORVEL', 'BALZUC']) {
        expect(r.maskedText, isNot(contains(n)),
            reason: '$t → ${r.maskedText}');
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
    final d = Dossier();
    await Ecluse.redact('Mme Brinenec est arrivée.', dossier: d);
    final r =
        await Ecluse.redact('Colère envers d’A. Brinenec Quorvel.', dossier: d);
    expect(r.maskedText, isNot(contains('Quorvel')), reason: r.maskedText);
    d.fermer();
  });

  test('P2-1847 : en capitales, un mot d’usage reste lisible (sonde)',
      () async {
    for (final t in [
      'AGITATION ENVERS B. DOULEUR.',
      'AGITATION ENVERS B. HYGIÈNE.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
  });
}
