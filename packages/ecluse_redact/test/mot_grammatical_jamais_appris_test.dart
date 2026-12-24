import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1095 : un mot grammatical n'est jamais appris comme nom. Phrases
// inventées ; les patronymes sont des noms courants, sans personne derrière.

const _consigne = 'Il ne faut pas la lever, jamais seule, toujours avec '
    'l’aide de deux personnes';

const _mots = [
  'ne', 'pas', 'très', 'toujours', 'jamais', 'seule', 'avec', 'deux', 'il', //
  'elle', 'la', 'le', 'les', 'un', 'une', 'et', 'ou', 'mais', 'car', 'que', //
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

/// Mots aussi patronymes : derrière un prénom connu, ils restent appris.
const _aussiPatronymes = {'le', 'ni', 'ou', 'si'};

String _phrase(String amorce, String mot) => amorce.replaceFirst(
    '%',
    amorce == amorce.toUpperCase()
        ? mot.toUpperCase()
        : '${mot[0].toUpperCase()}${mot.substring(1)}');

const _patronymes =
    'Martin Bernard Thomas Robert Richard Petit Durand Leroy Moreau Simon '
    'Laurent Lefebvre Michel Garcia David Bertrand Roux Vincent Fournier Morel '
    'Girard Andre Lefevre Mercier Dupont Lambert Bonnet Francois Martinez '
    'Legrand Garnier Faure Rousseau Blanc Guerin Muller Henry Roussel Nicolas '
    'Perrin Morin Mathieu Clement Gauthier Dumont Lopez Fontaine Chevalier '
    'Robin Masson Sanchez Gerard Nguyen Boyer Denis Lemaire Duval Joly Gautier '
    'Roger Roche Roy Noel Meyer Lucas Meunier Jean Perez Marchand Dufour '
    'Blanchard Marie Barbier Brun Dumas Brunet Schmitt Leroux Colin Fernandez '
    'Pierre Renard Arnaud Rolland Caron Aubert Giraud Leclerc Vidal Bourgeois '
    'Renaud Lemoine Picard Gaillard Philippe Leclercq Lacroix Fabre Dupuis '
    'Olivier Rodriguez Hubert Louis Charles Guillot Riviere Guillaume Adam Rey '
    'Moulin Gonzalez Berger Lecomte Menard Fleury Deschamps Carpentier Julien '
    'Benoit Paris Maillard Marchal Aubry Vasseur Renault Jacquet Collet '
    'Prevost Poirier Charpentier Royer Huet Baron Dupuy Pons Paul Laine Carre '
    'Breton Remy Schneider Perrot Guyot Barre Marty Cousin Boucher Bailly '
    'Collin Herve Poulain Gilbert Lebrun Cordier Weber Besson Legros Antoine '
    'Girardot Cuenot Vuillemin Pagnot Courtois Humbert Grosjean Pourcelot '
    'Jeannin Mougin Faivre Monnier Bouvier Millet Gros Ferry Pelletier Tessier '
    'Grandjean Vernier Ledoux Voisin Loiseau Carlier Delmas Chauvin Lamy '
    'Delaunay Pasquier Lagarde Bertin Pichon Gillet Lucien Navarro Coulon '
    'Perret Bouchet Launay Guillon Raynaud Chretien Tanguy Maillot Ferrand '
    'Besnard Verdier';

Future<String> _suite(String amorce, String suite) async {
  final d = Dossier();
  await Ecluse.redact(amorce, dossier: d);
  return (await Ecluse.redact(suite, dossier: d)).maskedText;
}

void main() {
  test('mots grammaticaux × 20 amorces : la consigne reste entière', () async {
    final perdues = <String>[];
    for (final mot in _mots) {
      for (final amorce in _amorces) {
        // « Claire Le » reste appris : patronyme porté.
        if (_aussiPatronymes.contains(mot) &&
            amorce.toLowerCase().contains('claire')) {
          continue;
        }
        for (final suite in ['$_consigne.', '${_consigne.toUpperCase()}.']) {
          if (await _suite(_phrase(amorce, mot), suite) != suite) {
            perdues.add('$mot × $amorce');
          }
        }
      }
    }
    expect(perdues, isEmpty);
  });

  test('dans un texte seul, la consigne reste entière', () async {
    final perdues = <String>[];
    for (final mot in _mots) {
      for (final amorce in _amorces) {
        if (_aussiPatronymes.contains(mot) &&
            amorce.toLowerCase().contains('claire')) {
          continue;
        }
        final texte = '${_phrase(amorce, mot)} $_consigne.';
        final masque = (await Ecluse.redact(texte)).maskedText;
        if (!masque.endsWith('$_consigne.')) perdues.add('$mot × $amorce');
      }
    }
    expect(perdues, isEmpty);
  });

  test('200 patronymes courants : tous encore appris', () async {
    final noms = _patronymes.split(' ');
    expect(noms.toSet().length, greaterThanOrEqualTo(200));
    final clairs = <String>[];
    for (final nom in noms) {
      if ((await _suite('Mme $nom dort.', 'Voir $nom demain.')).contains(nom)) {
        clairs.add(nom);
      }
    }
    expect(clairs, isEmpty);
  });

  test('« Le » derrière un prénom connu reste appris', () async {
    expect(await _suite('Mme Claire Le.', 'Voir Le demain.'),
        isNot(contains('Voir Le ')));
  });
}
