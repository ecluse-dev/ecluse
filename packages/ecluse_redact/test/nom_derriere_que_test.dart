import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Un patronyme seul derrière « que » ou une virgule restait en clair : « On
/// note que Quorvaux refuse. » (P2-1265). Noms fabriqués.
void main() {
  const noms = [
    'Quorvaux',
    'Tasselard',
    'Brelmont',
    'Morignon',
    'Dalvière',
    'Fenouel',
    'Le Quorvec',
    'Sarnot-Vaillec',
    'VELMONT',
    "D'Orvaux",
  ];
  const gabarits = [
    'On note que {N} refuse la douche.',
    'La famille dit qu’{N} a mal dormi.',
    "Il semble qu'{N} ne mange plus.",
    'Ce matin, {N} dort encore.',
    'En fin de journée, {N} se plaint du genou.',
    'À la relève, {N} s’est endormi au salon.',
    'On note que {N} n’a pas voulu manger.',
  ];

  test('le nom est masqué devant un verbe de personne', () async {
    for (final gabarit in gabarits) {
      for (final nom in noms) {
        final r = await Ecluse.redact(gabarit.replaceFirst('{N}', nom));
        final dernier = nom.split(RegExp("[ ']")).last;
        expect(r.maskedText, isNot(contains(dernier)), reason: '$gabarit $nom');
      }
    }
  });

  test('position : le nom seul, pas le verbe', () async {
    const texte = 'On note que Quorvaux refuse la douche.';
    final r = await Ecluse.redact(texte);
    expect(
      [for (final e in r.entities) (e.start, e.end)],
      [(12, 20)],
    );
  });

  test('restent lisibles : chose, organisme, commune, mot courant', () async {
    const textes = [
      'On note que Doliprane suffit.',
      'Il faut savoir que Besançon finance le transport.',
      'En pratique, Excel plante au démarrage.',
      'On note que Morteau refuse la demande.',
      'La semaine passée, Lundi refusait tout.',
      'On note que CPAM refuse le dossier.',
      'Il dit que Personne ne dort.',
      'Ce matin, Netsoins demande un mot de passe.',
      'Après le repas, Teams bloque encore.',
    ];
    for (final texte in textes) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte);
    }
  });

  test('repris plus loin et dans la pièce suivante du dossier', () async {
    final dossier = Dossier();
    final r = await Ecluse.redact(
      'On note que Quorvaux refuse. Quorvaux dort ensuite.',
      dossier: dossier,
    );
    expect(r.maskedText, isNot(contains('Quorvaux')));
    final s = await Ecluse.redact('Vu Quorvaux lundi.', dossier: dossier);
    expect(s.maskedText, isNot(contains('Quorvaux')));
  });
}
