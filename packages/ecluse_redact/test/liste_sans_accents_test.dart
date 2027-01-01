import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1827 : la liste des personnes du service ignore les accents. Mesure
/// P2-1809 : « Maelric » partait en clair quand la liste portait « Maëlric ».
/// Noms inventés.
Future<(String, String)> _masque(String texte, List<String> liste,
    {bool commeLaPage = false}) async {
  final connus = PatronymesConnus(liste);
  final d = Dossier(patronymesConnus: connus);
  if (commeLaPage) d.ajouterNomsDejaMasques(connus);
  final r = await Ecluse.redact(texte, dossier: d);
  return (r.maskedText, d.restore(r.maskedText));
}

void main() {
  for (final commeLaPage in [false, true]) {
    final voie = commeLaPage ? 'voie de la page' : 'Dossier seul';
    group(voie, () {
      for (final (liste, ecrit) in const [
        ('Maëlric', 'Maelric'),
        ('Maelric', 'Maëlric'),
        ('Bérion', 'Berion'),
        ('Zélou', 'ZELOU'),
        ('Zelou', 'Zélou'),
        ('Maëlric', 'maelric'),
        ('Maelric', 'maëlric'),
        ('Sabrélie Trémont', 'Sabrelie'),
        ('Aël de La Brinière', 'de La Briniere'),
      ]) {
        test('liste « $liste », texte « $ecrit »', () async {
          final texte = 'Appel de $ecrit ce soir.';
          final (masque, restaure) =
              await _masque(texte, [liste], commeLaPage: commeLaPage);
          expect(masque, isNot(contains(ecrit.split(' ').last)));
          expect(restaure, texte);
        });
      }

      test('accents décomposés dans le texte : masqué et restauré', () async {
        const texte = 'Appel de Mae\u0308lric ce soir.';
        final (masque, restaure) =
            await _masque(texte, ['Maelric'], commeLaPage: commeLaPage);
        expect(masque, isNot(contains('lric')));
        expect(restaure, texte);
      });

      test('un mot plus long n\'est pas repris', () async {
        const texte = 'Les Berionnais arrivent.';
        final (masque, _) =
            await _masque(texte, ['Bérion'], commeLaPage: commeLaPage);
        expect(masque, texte);
      });
    });
  }

  test('pièce suivante du même dossier, écriture sans accent', () async {
    final d = Dossier(patronymesConnus: PatronymesConnus(['Maëlric']));
    final a = await Ecluse.redact('Maëlric a dormi.', dossier: d);
    final b = await Ecluse.redact('Maelric a mangé.', dossier: d);
    expect(a.maskedText, isNot(contains('Maëlric')));
    expect(b.maskedText, isNot(contains('Maelric')));
    expect(d.restore(b.maskedText), 'Maelric a mangé.');
  });

  // Sonde de #2516 : l'écriture ajoutée coupait la lecture du nom qui suit.
  // Tout caractère masqué sans elle doit le rester.
  for (final (liste, texte, jamaisEnClair) in const [
    ('Zélou Quervaz', 'Zelou Quervaz de La Fontaine', ['Quervaz', 'Fontaine']),
    ('Zélou Quervaz', 'ZELOU QUERVAZ DE LA TOUR', ['QUERVAZ', 'TOUR']),
    ('Zélou Quervaz', 'Zelou Quervaz Le Gall', ['Quervaz', 'Gall']),
    ('Maëlric Quervaz', 'Maelric Quervaz de La Fontaine', ['Fontaine']),
    ('Lê Thanh', 'LE THANH de La Fontaine', ['THANH', 'Fontaine']),
  ]) {
    for (final commeLaPage in [false, true]) {
      test('additif : « $texte », ${commeLaPage ? 'page' : 'Dossier seul'}',
          () async {
        final (masque, restaure) =
            await _masque(texte, [liste], commeLaPage: commeLaPage);
        for (final mot in jamaisEnClair) {
          expect(masque, isNot(contains(mot)));
        }
        expect(restaure, texte);
      });
    }
  }

  for (final (liste, texte) in const [
    ('Lê', 'Le repas est servi.'),
    ('Lê Thanh', 'Le repas est servi.'),
    ('Dé', 'Prise de sang.'),
    ('Né', 'Ne pas oublier.'),
  ]) {
    test('un mot grammatical n\'est pas l\'écriture de « $liste »', () async {
      for (final commeLaPage in [false, true]) {
        final (masque, _) =
            await _masque(texte, [liste], commeLaPage: commeLaPage);
        expect(masque, texte);
      }
    });
  }

  test('sans liste, rien ne change', () async {
    const texte = 'Le sac est à côté, la cote est bonne.';
    final r = await Ecluse.redact(texte, dossier: Dossier());
    expect(r.maskedText, texte);
  });

  // Coût accepté (même règle que la décision 375 : le mot homonyme d'une entrée
  // est masqué partout) : écrit ici pour qu'un changement se voie.
  test('coût : « Côté » sur la liste masque aussi « cote »', () async {
    final (masque, restaure) = await _masque('La cote est notée.', ['Côté']);
    expect(masque, isNot(contains('cote')));
    expect(restaure, 'La cote est notée.');
  });
}
