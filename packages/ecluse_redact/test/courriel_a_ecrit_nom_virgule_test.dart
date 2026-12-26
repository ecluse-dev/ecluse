import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1310 : « Le 3 mars, Zavrillec, Ouandrine <…> a écrit : » laissait le nom
/// de famille en clair. Noms inventés (graine 1310) ; chemin mesuré :
/// `Ecluse.redact`.
void main() {
  const syllabes = [
    'quor', 'vau', 'zel', 'tig', 'ouan', 'bre', 'dak', 'lim', //
    'gof', 'nar', 'vel', 'dri', 'pel', 'zav', 'rill',
  ];
  const amorces = [
    'Le 3 mars, ',
    'Le lun. 3 mars 2026 à 10:00, ',
    '> Le 12/03/2026 09:15, ',
    '>> ',
    '',
  ];

  String mot(Random r, int n) {
    final s =
        List.generate(n, (_) => syllabes[r.nextInt(syllabes.length)]).join();
    return s[0].toUpperCase() + s.substring(1);
  }

  test('200 lignes « Nom, Prénom <adresse> a écrit » : 0 en clair', () async {
    final r = Random(1310);
    final enClair = <String>[];
    for (var i = 0; i < 200; i++) {
      final nom = mot(r, 3);
      final prenom = i.isEven ? mot(r, 2) : 'Paul';
      final famille = i % 7 == 0 ? nom.toUpperCase() : nom;
      final texte = '${amorces[i % amorces.length]}$famille, $prenom '
          '<contact$i@exemple.fr> a écrit :\n> Bonjour.\n';
      final rendu = await Ecluse.redact(texte);
      final masque = rendu.maskedText.toLowerCase();
      if (masque.contains(nom.toLowerCase()) ||
          masque.contains(prenom.toLowerCase()) ||
          Ecluse.restore(rendu.maskedText, rendu.mapping) != texte) {
        enClair.add('cas $i');
      }
    }
    expect(enClair, isEmpty);
  });

  test('« Le 3 mars, Paul <…> a écrit » inchangé', () async {
    final r = await Ecluse.redact(
      'Le 3 mars, Paul <paul@exemple.fr> a écrit :',
    );
    expect(r.maskedText, 'Le 3 mars, [NOM_1] <[EMAIL_1]> a écrit :');
  });

  test('le patronyme est repris plus loin', () async {
    final r = await Ecluse.redact(
      'Le 3 mars, Zavrillec, Ouandrine <o@exemple.fr> a écrit :\n'
      'Zavrillec confirme.\n',
    );
    expect(r.maskedText, isNot(contains('Zavrillec')));
  });

  // Ce qui précède la virgule n'est pas un nom : seul le prénom reste masqué.
  for (final avant in [
    'Bonjour', 'Lundi', 'Mars', 'Monday', 'Merci', 'Cordialement', //
    'Le 3 mars à Vesoul', 'Hier soir', 'Service Qualité', 'Secrétariat',
  ]) {
    test('pas un nom de famille devant la virgule : $avant', () async {
      final r = await Ecluse.redact(
        '$avant, Paul <paul@exemple.fr> a écrit :',
      );
      final noms = r.entities.where((e) => e.type == EntityType.nom);
      expect(noms.map((e) => e.value), ['Paul']);
    });
  }
}
