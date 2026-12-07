import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-427, reprise 3 après le troisième passage de la sonde sur #769 : 202
/// régressions sur les abréviations de voie d'une ou deux lettres SANS point
/// derrière un prénom composé ou « Prénom Martin ». Textes synthétiques.
/// Chemin mesuré : `Ecluse.redact` puis `Ecluse.restore`.
///
/// Le mécanisme (nom prolongé qui chevauche l'adresse : l'adresse gagne, le
/// prénom part en clair) est traité deux fois : les abréviations de voie sont
/// une borne quand un code postal ou un numéro suit ; et un filet remplace tout
/// nom prolongé qui touche un autre candidat par le nom que `main` aurait posé,
/// sans liste (abréviation inventée « Xq »).
void main() {
  final cas = <(String, List<String>)>[
    for (final c in [
      'Jean Pierre',
      'Anne Marie',
      'Paul Martin',
      'Marie Martin'
    ])
      for (final v in [
        'R',
        'Pl',
        'Sq',
        'Av',
        'Bd',
        'AV',
        'BD',
        'PL',
        'Ch',
        'CH',
        'r',
        // Abréviation inventée, absente de toutes les listes : seul le filet
        // la couvre.
        'Xq',
        'XQ',
        'Zv',
      ])
        for (final sep in [' ', '\n'])
          ('$c $v Carnot${sep == ' ' ? ' ' : sep}70000 Vesoul', c.split(' ')),
    // Numéro de voie au lieu du code postal sur la même ligne.
    ('Jean Pierre Bd 12 Foch', ['Jean', 'Pierre']),
    ('Anne Marie Av 3 des Lilas', ['Anne', 'Marie']),
    // Section 3 du rapport : « mot. » suivi d'un code postal, nom courant. La
    // prolongation du prénom composé est retirée (reprise 4) : seuls les
    // prénoms, masqués comme sur `main`, sont vérifiés.
    ('Jean Pierre Delorme. 70000 Vesoul', ['Jean', 'Pierre', 'Vesoul']),
    (
      'Anne Marie Delorme. Adresse : 12 rue des Lilas 70000 Vesoul',
      ['Anne', 'Lilas']
    ),
    ('Jean Pierre Delorme. Habite à 70000 Vesoul', ['Jean', '70000']),
  ];

  for (final (texte, mots) in cas) {
    test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final m in mots) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Une initiale sans nombre derrière n'est pas une voie : le prénom reste
  // masqué comme sur `main` (le patronyme qui suit l'initiale reste une limite
  // de `main`, pas une régression).
  for (final texte in [
    'Jean Pierre R Dupont est venu.',
    'Anne Marie Bd Dupont est venue.',
  ]) {
    test('prénom masqué comme main : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('Anne')));
      expect(r.maskedText, isNot(contains('Jean')));
      expect(r.maskedText, isNot(contains('Pierre')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Le filet, sans aucune liste : une abréviation INVENTÉE, absente de toutes
  // les listes, dont l'adresse voisine recouvre la prolongation (l'adresse
  // « Xq Carnot 70000 Vesoul » d'un détecteur qui la connaîtrait) : le nom
  // reprend la fin de `main`.
  group('filet : finSansEmpietement', () {
    const texte = 'Jean Pierre Xq Carnot 70000 Vesoul';
    final finMain = 'Jean Pierre'.length;
    final fin = 'Jean Pierre Xq'.length;

    test('extension qui touche un autre candidat : fin de main', () {
      expect(
        NameDetector.finSansEmpietement(
            finMain, fin, [(texte.indexOf('Xq'), texte.length)]),
        finMain,
      );
    });
    test('extension qui touche un autre candidat par un seul caractère', () {
      expect(
        NameDetector.finSansEmpietement(finMain, fin, [(fin - 1, fin + 8)]),
        finMain,
      );
    });
    test('aucun candidat voisin : prolongation conservée', () {
      expect(NameDetector.finSansEmpietement(finMain, fin, []), fin);
      expect(
        NameDetector.finSansEmpietement(
            finMain, fin, [(texte.indexOf('Carnot'), texte.length)]),
        fin,
      );
    });
    test('pas de prolongation : rien à rendre', () {
      expect(
        NameDetector.finSansEmpietement(finMain, finMain, [(0, 99)]),
        finMain,
      );
    });
  });
}
