// P2-1382 : un prénom déjà masqué dans le `Dossier` est repris écrit tout en
// minuscules. Données inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<(Dossier, RedactResult)> _suite(String prenom, String suite) async {
  final d = Dossier();
  await Ecluse.redact('Je prépare la synthèse de Mme $prenom Zorbavel.',
      dossier: d);
  return (d, await Ecluse.redact(suite, dossier: d));
}

void main() {
  test('le prénom repris en minuscules est masqué à sa place', () async {
    for (final prenom in ['Julie', 'Karim', 'Élodie', 'Nadia']) {
      final bas = prenom.toLowerCase();
      final suite = 'Au repas, $bas a peu mangé.';
      final (d, r) = await _suite(prenom, suite);
      final e = r.entities.single;
      expect((e.start, e.end), (10, 10 + bas.length), reason: prenom);
      expect(r.maskedText, isNot(contains(bas)), reason: prenom);
      expect(d.restore(r.maskedText), suite, reason: prenom);
    }
  });

  test('un prénom qui est aussi un mot reste lisible dans son emploi ordinaire',
      () async {
    const cas = {
      'Rose': 'Range le classeur rose avec le reste.',
      'Claire': 'La consigne doit rester claire.',
      'Marc': 'Le marc de café part au compost.',
      'Pierre': 'La pierre du seuil est glissante.',
      'Ambre': 'La résine a une teinte ambre.',
      'Iris': 'Les iris sont fanés.',
      'Aurore': 'Le départ se fait à l’aurore.',
      'Marguerite': 'Il reste une marguerite dans le vase.',
      'Victoire': 'La victoire de samedi a plu.',
    };
    for (final MapEntry(key: prenom, value: suite) in cas.entries) {
      final (_, r) = await _suite(prenom, suite);
      expect(r.maskedText, suite, reason: prenom);
    }
  });

  test('sans dossier, ou dans un dossier neuf, rien ne change', () async {
    const suite = 'Au repas, julie a peu mangé.';
    final (d, _) = await _suite('Julie', 'Rien à noter.');
    d.fermer();
    expect((await Ecluse.redact(suite)).maskedText, suite);
    expect((await Ecluse.redact(suite, dossier: Dossier())).maskedText, suite);
  });
}
