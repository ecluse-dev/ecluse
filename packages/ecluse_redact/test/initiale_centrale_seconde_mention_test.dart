/// P2-1069 (décision 287) : le patronyme de « Prénom I. Nom » est masqué aussi
/// à ses autres mentions dans le même texte, comme dans la pièce suivante d'un
/// dossier. Phrases et noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  Future<String> masque(String t, [Dossier? d]) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  for (final (texte, nom) in [
    ('Vu Margit G. Åkesson lundi. Åkesson rappelle.', 'Åkesson'),
    ('Vu Margit G. Åkesson lundi. ÅKESSON rappelle.', 'ÅKESSON'),
    ('Åkesson a appelé. Vu Margit G. Åkesson lundi.', 'Åkesson'),
    ('Contacter Kenji S. Adebisi demain.\nAdebisi confirmera.', 'Adebisi'),
    ('Vu Dobroslav T. van Holubek. Holubek revient.', 'Holubek'),
    ('Vu Radomir P. Wróblicz. Courrier de Wróblicz joint.', 'Wróblicz'),
    ('Kenji L. Brumel-Quorvaux est là. Brumel-Quorvaux dort.', 'Quorvaux'),
  ]) {
    test('toutes les mentions masquées : $texte', () async {
      expect(await masque(texte), isNot(contains(nom)));
    });

    test('restauration à l’identique : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('la pièce suivante masque toujours le patronyme', () async {
    final d = Dossier();
    await masque('Vu Margit G. Åkesson lundi. Åkesson rappelle.', d);
    expect(await masque('Åkesson viendra.', d), isNot(contains('Åkesson')));
  });

  test('un mot courant pris pour patronyme n’est pas repris', () async {
    const suite = 'Petit à petit, tout rentre dans l’ordre.';
    expect(await masque('Vu Claude A. Petit lundi. $suite'), endsWith(suite));
  });

  test('sans « Prénom I. Nom », rien de plus n’est masqué', () async {
    const texte = 'Voir Annexe B. Protocole. Le protocole est joint.';
    expect(await masque(texte), texte);
  });

  test('le temps de lecture reste proportionnel au texte', () async {
    String piece(int n) => [
          for (var i = 0; i < n; i++)
            'Vu Margit G. Åkesson lundi. Åkesson rappelle. '
        ].join();
    Future<int> duree(int n) async {
      final chrono = Stopwatch()..start();
      await masque(piece(n));
      return chrono.elapsedMicroseconds;
    }

    await duree(50);
    final petit = await duree(100);
    final grand = await duree(400);
    expect(grand, lessThan(petit * 16));
  });
}
