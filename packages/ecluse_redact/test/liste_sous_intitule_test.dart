// P2-1820 : une liste sous « Résidents », « Présents », « Absents » ou
// « Participants » est lue comme des noms (spec P2-1813, variante E).
// Noms inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> masque(String texte, {Dossier? dossier}) async {
  final r = await Ecluse.redact(texte, dossier: dossier);
  if (dossier == null) {
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }
  return r.maskedText;
}

void aucunNomEnClair(String sortie, List<String> noms) {
  for (final nom in noms) {
    expect(sortie, isNot(contains(nom)), reason: sortie);
  }
}

void main() {
  const noms = ['Zorvor', 'QUELDA', 'Balzuc'];

  test('les quatre dispositions', () async {
    for (final titre in [
      'Résidents',
      'Présents',
      'Absents',
      'Participants',
      'RÉSIDENTS',
    ]) {
      for (final texte in [
        '$titre : Zorvor, QUELDA et Balzuc',
        '$titre :\nZorvor\nQUELDA\nBalzuc',
        '$titre\n- Zorvor\n- QUELDA\n- Balzuc',
        '$titre\r\nZorvor\r\nQUELDA\r\nBalzuc\r\n',
        'Chambre\t$titre\n1\tZorvor\n2\tQUELDA\n3\tBalzuc',
        '$titre\tZorvor\tQUELDA\tBalzuc',
      ]) {
        aucunNomEnClair(await masque(texte), noms);
      }
    }
  });

  test('un mot seul est masqué aussi', () async {
    aucunNomEnClair(await masque('Absents : Zorvor'), ['Zorvor']);
  });

  test('une annotation derrière le nom ne coupe pas la liste', () async {
    for (final suite in [
      ' (ch. 12)',
      ' ch. 12',
      ' absent',
      ' - sorti',
      ' 82 ans',
      ' : dort',
    ]) {
      aucunNomEnClair(await masque('Présents :\nZorvor$suite\nBalzuc'),
          ['Zorvor', 'Balzuc']);
    }
  });

  test('en tableau, « ch. 12 » ne coupe pas la colonne', () async {
    aucunNomEnClair(
        await masque('Chambre\tRésidents\n1\tZorvor ch. 12\n2\tBalzuc\n'
            '3\tQuelda'),
        ['Zorvor', 'Balzuc', 'Quelda']);
  });

  test('la liste s’arrête au premier élément sans forme de nom', () async {
    final sortie = await masque('Présents :\nZorvor\nrien à signaler\nBalzuc');
    expect(sortie, contains('Balzuc'));
    final apresVide = await masque('Présents :\nZorvor\n\nBalzuc');
    expect(apresVide, contains('Balzuc'));
  });

  test('témoins de la fiche et mots ordinaires : lisibles', () async {
    for (final texte in [
      'Absents : néant',
      'Équipe : nuit',
      'Présents : 12',
      'Participants : voir feuille',
      'Absents : Néant',
      'Équipe : Zorvor',
      'Présents :\nRepas\nSieste\nAnimation',
      // Moins de la moitié passe le filtre : rien n'est pris.
      'Résidents : Cuisine, Néant, Nuit',
    ]) {
      expect(await masque(texte), texte);
    }
  });

  test('le mot n’est repris ni dans le texte ni dans le dossier', () async {
    const suite = 'La cuisine ferme. Cuisine propre.';
    final sortie = await masque('Absents : Cuisine\n\n$suite');
    expect(sortie, endsWith(suite));
    final dossier = Dossier();
    await masque('Absents : Cuisine', dossier: dossier);
    expect(await masque(suite, dossier: dossier), suite);
    await masque('Absents : Zorvor', dossier: dossier);
    const revoir = 'Revoir Zorvor ce matin.';
    expect(await masque(revoir, dossier: dossier), revoir);
  });
}
