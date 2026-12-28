import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Liste des personnes connues (P2-1574) : une entrée de plusieurs mots vaut
/// pour l'écriture entière **et** pour chacun de ses mots. Noms inventés.
Future<String> _masque(List<String> liste, String texte) async {
  final d = Dossier(patronymesConnus: PatronymesConnus(liste));
  final r = await Ecluse.redact(texte, dossier: d);
  expect(d.restore(r.maskedText), texte);
  return r.maskedText;
}

void main() {
  test('le patronyme seul d\'une entrée « Prénom Nom » est masqué', () async {
    expect(
        await _masque(['Julie Zorbanec'], 'Merci de voir Zorbanec ce matin.'),
        'Merci de voir [NOM_1] ce matin.');
  });

  test('« NOM Prénom » : chacun des deux mots seul', () async {
    expect(
        await _masque(['ZORBANEC Julie'], 'Merci de voir Zorbanec ce matin.'),
        'Merci de voir [NOM_1] ce matin.');
    expect(await _masque(['ZORBANEC Julie'], 'Appeler Julie avant midi.'),
        'Appeler [NOM_1] avant midi.');
  });

  test('l\'écriture entière reste un seul jeton', () async {
    expect(await _masque(['Julie Zorbanec'], 'Merci de voir Julie Zorbanec.'),
        'Merci de voir [NOM_1].');
  });

  test('les particules de l\'entrée ne sont pas retenues seules', () async {
    const texte = 'La douche est faite. De retour à midi. Van garé devant.';
    for (final entree in const [
      'La Zorbanec',
      'de Zorbanec',
      'Van Zorbanec',
    ]) {
      expect(await _masque([entree], texte), texte, reason: entree);
    }
  });

  test('un nom à particule seul reste cherché en entier', () async {
    expect(await _masque(['de La Fontaine'], 'Courrier pour De La Fontaine.'),
        'Courrier pour [NOM_1].');
  });

  test('civilités, titres et marques de naissance ne sont pas retenus seuls',
      () async {
    const texte = 'Madame le maire vient. Docteur de garde absent. '
        'Née en mai, elle va bien.';
    expect(
        await _masque(['Madame Zorbanec', 'DOCTEUR Kermoudic'], texte), texte);
    expect(await _masque(['Zorbanec née Kermoudic'], texte), texte);
  });

  test('une initiale et un sigle sont écartés sans refuser l\'entrée',
      () async {
    final l = PatronymesConnus(['K. Zorbanec', 'EVA Kermoudic']);
    expect(l.length, 2);
    const texte = 'Douleur EVA 6/10, vitamine K. donnée.';
    expect(await _masque(['K. Zorbanec', 'EVA Kermoudic'], texte), texte);
    expect(await _masque(['EVA Kermoudic'], 'Merci de voir Kermoudic.'),
        'Merci de voir [NOM_1].');
  });

  test('particule élidée détachée, ponctuation collée retirée', () async {
    expect(await _masque(['d\'Zorbanec Julie'], 'Merci de voir Zorbanec.'),
        'Merci de voir [NOM_1].');
    expect(await _masque(['Zorbanec, Julie'], 'Merci de voir Zorbanec.'),
        'Merci de voir [NOM_1].');
  });

  test('le nombre d\'entrées ne compte pas les mots', () {
    final l = PatronymesConnus(['Julie Zorbanec', 'julie  zorbanec']);
    expect(l.length, 1);
    expect(l.toString(), 'PatronymesConnus(1 nom)');
    l.vider();
    expect(l.length, 0);
    expect(l.isEmpty, isTrue);
  });

  test('ajout à un dossier ouvert', () async {
    final d = Dossier()
      ..ajouterPatronymes(PatronymesConnus(['Julie Zorbanec']));
    final r = await Ecluse.redact('Merci de voir Zorbanec.', dossier: d);
    expect(r.maskedText, 'Merci de voir [NOM_1].');
  });
}
