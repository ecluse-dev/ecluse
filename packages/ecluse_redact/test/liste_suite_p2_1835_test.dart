// P2-1835 : la liste sous « Résidents » ou « Présents » ne s'arrête plus à
// « Mme Durand » ni à un nom composé, la colonne voisine est lue, un intitulé
// de colonne et une fréquence de traitement ne sont pas des noms. Noms inventés.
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
  test('la suite après « Mme Durand » est lue', () async {
    for (final texte in [
      'Présents : Mme Durand, Zorvor, Balzuc',
      'Présents : M. Durand et Zorvor, Balzuc',
      'Présents :\nMme Durand\nZorvor\nBalzuc',
      'Présents\n- Zorvor\n- Madame Durand (ch. 3)\n- Balzuc',
    ]) {
      aucunNomEnClair(await masque(texte), ['Durand', 'Zorvor', 'Balzuc']);
    }
  });

  test('la suite après un nom composé est lue, et le nom composé aussi',
      () async {
    for (final compose in [
      'Jean Quemard',
      'Da Silva',
      "D'Alvarez",
      'O’Quemard',
      'McQuemard',
      'Œuvrard',
    ]) {
      for (final texte in [
        'Présents : $compose, Zorvor, Balzuc',
        'Présents :\n$compose\nZorvor\nBalzuc',
      ]) {
        final sortie = await masque(texte);
        aucunNomEnClair(sortie, ['Quemard', 'Silva', 'Alvarez', 'Œuvrard']);
        aucunNomEnClair(sortie, ['Zorvor', 'Balzuc']);
      }
    }
  });

  test('la colonne voisine est lue, cases vides comprises', () async {
    for (final texte in [
      'Présents\tAbsents\nZorvor\tBalzuc\nQuelda\tVintan',
      'Présents\tAbsents\nZorvor\t\nQuelda\tBalzuc\n\tVintan',
    ]) {
      final sortie = await masque(texte);
      aucunNomEnClair(sortie, ['Zorvor', 'Balzuc', 'Quelda', 'Vintan']);
      expect(sortie, startsWith('Présents\tAbsents\n'), reason: sortie);
    }
  });

  test('un intitulé de colonne n\'est pas un nom', () async {
    for (final texte in [
      'Résidents\tChambre',
      'Résidents\tChambre\tObservations',
      'Présents\tAbsents',
      'Résidents\tGIR',
    ]) {
      expect(await masque(texte), texte);
    }
    aucunNomEnClair(await masque('Présents\tZorvor\tBalzuc'), [
      'Zorvor',
      'Balzuc',
    ]);
  });

  test('une fréquence de traitement sous la liste n\'est pas un nom', () async {
    for (final ligne in [
      'Lovenox : 1 par jour',
      'Lovenox : 2 fois par jour.',
      'Lovenox - 1/j',
      'Lovenox : 3x/j',
      'Lovenox : 1 par semaine',
    ]) {
      final sortie = await masque('Absents :\nZorvor\n$ligne');
      expect(sortie, contains(ligne), reason: sortie);
      aucunNomEnClair(sortie, ['Zorvor']);
    }
    // Une autre annotation chiffrée reste celle d'une personne.
    for (final ligne in [
      'Balzuc : 1 g à midi',
      'Balzuc : 2 par jour de sortie'
    ]) {
      aucunNomEnClair(await masque('Présents :\n$ligne'), ['Balzuc']);
    }
  });

  test('le dossier n\'apprend rien de ces listes', () async {
    final dossier = Dossier();
    await masque('Présents : Mme Durand, Da Silva, Balzuc', dossier: dossier);
    final suite = await masque('Revoir Balzuc demain.', dossier: dossier);
    expect(suite, 'Revoir Balzuc demain.');
  });
}
