import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1105 : un mot grammatical appris comme nom n'est repris qu'avec sa
// capitale. Phrases inventées, sans personne réelle derrière.

const _consigne =
    'Il ne faut pas la lever, très bien, toujours elle. NE PAS LEVER.';

const _mots = [
  'ne', 'pas', 'très', 'toujours', 'jamais', 'seule', 'avec', 'deux', 'il', //
  'elle', 'un', 'une', 'et', 'ou', 'mais', 'car', 'que', //
  'qui', 'si', 'ni', 'non', 'oui', 'plus', 'moins', 'peu', 'trop', 'bien', //
  'aussi', 'encore', 'enfin', 'souvent', 'parfois', 'rarement', 'sans', //
  'sauf', 'sous', 'sur', 'dans', 'chez', 'pour', 'par', 'vers', 'entre', //
  'avant', 'après', 'pendant', 'depuis', 'quand', 'lorsque', 'sinon', //
  'seulement', 'uniquement', 'vite', 'ici', 'rien', 'aucun', 'chaque', //
  'quelques', 'plusieurs', 'beaucoup', 'bientôt', 'longtemps', 'désormais',
];

const _amorces = [
  'DR % APPELLE.', 'MME % DORT.', 'M. % ARRIVE.', 'Dr % appelle.', //
  'Mme % dort.', 'MME %.', 'Mme %.', 'M. % est là.', 'Dr % Martin.', //
  'Mme Claire %.', 'CLAIRE % ARRIVE.', 'Mme % Claire.', 'Dr %, urologue.', //
  'LE DOSSIER DE MME %.', 'MADAME % REFUSE.', 'M % PART.', //
  'Pr % signale.', 'Infirmière %.', 'Monsieur % attend.', 'Docteur % revient.',
];

String _phrase(String amorce, String mot) => amorce.replaceFirst(
    '%',
    amorce == amorce.toUpperCase()
        ? mot.toUpperCase()
        : '${mot[0].toUpperCase()}${mot.substring(1)}');

// « Il » ouvre la consigne avec sa capitale : appris comme nom, il reste repris
// (règle 2). La négation et le reste de la consigne sont intacts.
bool _intacte(String mot, String masque) =>
    masque.endsWith(_consigne) ||
    mot == 'il' && masque.endsWith(_consigne.substring('Il'.length));

Future<String> _suite(String amorce, String suite) async {
  final d = Dossier();
  await Ecluse.redact(amorce, dossier: d);
  return (await Ecluse.redact(suite, dossier: d)).maskedText;
}

Future<String> _seul(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  test('mots × 20 amorces : la consigne reste entière, dossier', () async {
    final perdues = <String>[];
    for (final mot in _mots) {
      for (final amorce in _amorces) {
        if (!_intacte(mot, await _suite(_phrase(amorce, mot), _consigne))) {
          perdues.add('$mot × $amorce');
        }
      }
    }
    expect(perdues, isEmpty);
  });

  test('mots × 20 amorces : la consigne reste entière, texte seul', () async {
    final perdues = <String>[];
    for (final mot in _mots) {
      for (final amorce in _amorces) {
        final masque = await _seul('${_phrase(amorce, mot)} $_consigne');
        if (!_intacte(mot, masque)) perdues.add('$mot × $amorce');
      }
    }
    expect(perdues, isEmpty);
  });

  test('avec sa capitale, le patronyme attesté reste repris (sonde #1677)',
      () async {
    for (final (amorce, suite, nom) in [
      ('Mme Sans dort.', 'Sans refuse le repas.', 'Sans'),
      ('MME TARD APPELLE.', 'TARD RAPPELLERA.', 'TARD'),
      (
        'Patient : SA Marie, né le 12/03/1950.',
        'La fille de Sa a appelé.',
        'Sa'
      ),
      ('Dr Mais, cardiologue.', 'Courrier signé Mais.', 'Mais'),
      (
        'Mme Claire Celle habite 12 rue des Lilas.',
        'Voir Celle demain.',
        'Celle'
      ),
      ('Monsieur Deux, tél 06 12 34 56 78.', 'Deux refuse le repas.', 'Deux'),
      ('L’infirmière Vite est de garde.', 'Voir Vite demain.', 'Vite'),
      ('Madame Lucie PAS, chambre 4.', 'Traitement de Pas : inchangé.', 'Pas'),
      ('Mme Rien dort.', 'Voir Rien demain.', 'Rien'),
      ('CHEZ, Claire', 'Mme Chez sort demain.', 'Chez'),
    ]) {
      final dansLeDossier = await _suite(amorce, suite);
      expect(
          dansLeDossier,
          isNot(
              matches(RegExp('(?<![\\p{L}])$nom(?![\\p{L}])', unicode: true))),
          reason: '$amorce ‖ $suite');
      final seul = await _seul('$amorce $suite');
      expect(
          seul,
          isNot(
              matches(RegExp('(?<![\\p{L}])$nom(?![\\p{L}])', unicode: true))),
          reason: '$amorce $suite');
    }
  });

  test('en capitales : repris sauf à côté d’un mot grammatical ou infinitif',
      () async {
    for (final suite in [
      'NE PAS LEVER.',
      'PAS DE SEL.',
      'REPAS SANS SEL.',
      'IL NE FAUT PAS LA LEVER.',
    ]) {
      expect(await _suite('Mme Pas dort.', suite), suite);
      expect(await _suite('Mme Sans dort.', suite), suite);
    }
    expect(await _suite('Mme Sans dort.', 'SANS REFUSE LE REPAS.'),
        isNot(startsWith('SANS')));
    expect(await _suite('Mme Pas dort.', 'VOIR PAS. MERCI.'),
        isNot(contains('PAS')));
  });

  test('en minuscules, jamais repris ; la première mention reste masquée',
      () async {
    const suite = 'il ne faut pas la lever, sans sel, toujours, deux fois.';
    for (final mot in const ['Pas', 'Ne', 'Sans', 'Toujours', 'Deux']) {
      expect(await _suite('Mme $mot dort.', suite), suite);
      expect(await _seul('Mme $mot dort.'),
          'Mme $mot dort.'.replaceFirst('Mme $mot', '[NOM_1]'));
    }
  });

  test('derrière une civilité, le nom reste masqué en minuscules', () async {
    final masque = await _suite('Mme Sans dort.', 'mme sans, sans sel.');
    expect(masque, startsWith('mme [NOM_'));
    expect(masque, endsWith(', sans sel.'));
  });

  test('un voisin lu avec le mot écarté reste masqué', () async {
    final masque = await _suite('Mme Pas dort.', 'M. Quorvel Martin, pas là.');
    expect(masque, isNot(contains('Quorvel')));
    expect(masque, endsWith(', pas là.'));
  });

  test('croissance : le coût reste proche du linéaire', () async {
    Future<int> temps(int lignes) async {
      final d = Dossier();
      await Ecluse.redact('Mme Pas dort.', dossier: d);
      final texte = List.filled(lignes, 'Il ne faut pas la lever.').join('\n');
      final chrono = Stopwatch()..start();
      await Ecluse.redact(texte, dossier: d);
      return chrono.elapsedMilliseconds;
    }

    await temps(50);
    final petit = await temps(200);
    final grand = await temps(800);
    expect(grand, lessThan(petit * 10 + 500));
  });

  // Sonde de #1688 : une particule voisine ne suffit pas à démasquer.
  test('en capitales, à côté d’une particule : le nom reste masqué', () async {
    for (final nom in ['Sans', 'Deux', 'Tard', 'Bien', 'Vite']) {
      for (final gabarit in [
        'VOIR % LE 12 MARS.', 'REPAS DE %.', 'DOSSIER DE %', '% A CHUTE.', //
        'SORTIE DE % PREVUE.',
      ]) {
        final d = Dossier();
        await Ecluse.redact('Mme $nom dort.', dossier: d);
        final suite = gabarit.replaceFirst('%', nom.toUpperCase());
        final r = await Ecluse.redact(suite, dossier: d);
        expect(r.maskedText, isNot(contains(nom.toUpperCase())), reason: suite);
      }
    }
  });
}
