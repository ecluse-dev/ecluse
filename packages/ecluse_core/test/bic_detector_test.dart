import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

// BIC (P2-1008, décision 270). Toutes les valeurs sont tirées d'une graine
// fixe : aucune n'est réelle.

const _lettres = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

String _tire(Random r, int n, String alphabet) =>
    List.generate(n, (_) => alphabet[r.nextInt(alphabet.length)]).join();

String _bic(Random r, int i, String pays) {
  final base =
      '${_tire(r, 4, _lettres)}$pays${_tire(r, 2, '${_lettres}23456789')}';
  return i.isEven ? base : '$base${_tire(r, 3, '${_lettres}0123456789')}';
}

/// IBAN français à clé juste (ISO 7064 mod 97-10), banque au hasard.
String _iban(Random r) {
  final bban = _tire(r, 23, '0123456789');
  final reste = BigInt.parse('${bban}152700') % BigInt.from(97);
  return 'FR${(98 - reste.toInt()).toString().padLeft(2, '0')}$bban';
}

void main() {
  const detector = BicDetector();

  List<String> lus(String texte) =>
      [for (final e in detector.detect(texte)) e.value];

  test('0 / 200 en clair derrière un libellé', () {
    for (final libelle in [
      'BIC : ',
      'BIC: ',
      'bic=',
      'BIC ',
      'Code BIC/SWIFT : ',
      'SWIFT : ',
      'Code SWIFT ',
      'BIC (SWIFT) : ',
      'BIC de la banque : ',
      'Code banque international : ',
      'BIC :\n',
    ]) {
      final r = Random(42);
      var enClair = 0;
      for (var i = 0; i < 200; i++) {
        final v = _bic(r, i, const ['FR', 'BE', 'CH', 'DE'][i % 4]);
        if (!lus('$libelle$v.').contains(v)) enClair++;
      }
      expect(enClair, 0, reason: libelle);
    }
  });

  test('0 / 200 en clair à côté d’un IBAN', () {
    final formes = <String Function(String, String)>[
      (i, b) => '$i $b',
      (i, b) => '$i - $b',
      (i, b) => '$i\n$b',
      (i, b) => '$i ($b)',
      (i, b) => '$b $i',
      (i, b) => '$b\n$i',
    ];
    for (var f = 0; f < formes.length; f++) {
      final r = Random(7);
      var enClair = 0;
      for (var i = 0; i < 200; i++) {
        final v = _bic(r, i, 'FR');
        if (!lus(formes[f](_iban(r), v)).contains(v)) enClair++;
      }
      expect(enClair, 0, reason: 'forme $f');
    }
  });

  test('0 masquage sur 500 mots en capitales sans contexte', () {
    final r = Random(11);
    var masques = 0;
    for (var i = 0; i < 500; i++) {
      // Code pays réel en positions 5 et 6 : le cas le plus défavorable.
      final mot = _bic(r, i, 'FR');
      masques += lus('Le mot $mot figure au planning.').length;
    }
    expect(masques, 0);
  });

  test('témoins : mots ordinaires et pays différent de l’IBAN', () {
    final iban = _iban(Random(3));
    expect(lus('$iban VIREMENT'), isEmpty);
    expect(lus('$iban\nBONJOURS'), isEmpty);
    expect(lus('BIC : BONJOURS'), isEmpty);
    expect(lus('Un Bic noir et un bloc.'), isEmpty);
    expect(lus('SWIFT ou virement ?'), isEmpty);
  });

  test('écriture par groupes', () {
    expect(lus('BIC : ZZZA FR PP 886'), ['ZZZA FR PP 886']);
  });

  // P2-1637 : un BIC écrit en minuscules derrière son libellé.
  test('minuscules : 0 / 200 en clair derrière un libellé', () {
    for (final libelle in [
      'BIC : ',
      'bic=',
      'BIC ',
      'Code BIC ',
      'BIC/SWIFT : ',
      'Merci de noter : SWIFT n° ',
      'Son BIC est le ',
      'Son Code BIC est le ',
      'BIC :\n',
    ]) {
      final r = Random(1637);
      var enClair = 0;
      for (var i = 0; i < 200; i++) {
        final v =
            _bic(r, i, const ['FR', 'BE', 'CH', 'DE'][i % 4]).toLowerCase();
        if (!lus('$libelle$v.').contains(v)) enClair++;
      }
      expect(enClair, 0, reason: libelle);
    }
    // Au fil d'une phrase, sans deux-points : les codes français seulement.
    expect(lus('Le BIC zzzafrpp pour le virement.'), ['zzzafrpp']);
    expect(lus('BIC\tzzzafr2a886\tagence'), ['zzzafr2a886']);
  });

  test('minuscules : les mots d’un formulaire restent lisibles', () {
    for (final t in [
      'BIC : indisponible',
      'BIC : en attente',
      'BIC : inconnu.',
      'BIC : manquant',
      'BIC manquant.',
      'BIC : bancaire',
      'SWIFT obligatoire pour les virements',
      'BIC : transmis',
      'Les chiffres du BIC chiffres compris',
      'Un bic fluorescent et un bloc.',
      'un bic bleu marine.',
      'BIC : communiqué demain',
      'BIC : ci-joint',
      'Le BIC demandez-le à la banque',
    ]) {
      expect(lus(t), isEmpty, reason: t);
    }
    // Sans libellé, rien ne change.
    expect(lus('Le mot zzzafrpp figure au planning.'), isEmpty);
  });

  test('« est le » mène à la valeur en capitales aussi', () {
    expect(lus('Son BIC est le ZZZAFRPP.'), ['ZZZAFRPP']);
  });
}
