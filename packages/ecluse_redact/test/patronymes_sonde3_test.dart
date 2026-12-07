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
    for (final c in ['Jean Pierre', 'Anne Marie', 'Paul Martin', 'Marie Martin'])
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
    // Section 3 du rapport : « mot. » suivi d'un code postal, nom courant.
    ('Jean Pierre Delorme. 70000 Vesoul', ['Delorme']),
    ('Anne Marie Delorme. Adresse : 12 rue des Lilas 70000 Vesoul', ['Delorme']),
    ('Jean Pierre Delorme. Habite à 70000 Vesoul', ['Delorme']),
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

  // Les initiales ne sont pas des voies sans code postal ni numéro derrière.
  for (final (texte, mot) in [
    ('Jean Pierre R Dupont est venu.', 'Dupont'),
    ('Anne Marie Bd Dupont est venue.', 'Dupont'),
  ]) {
    test('non régression (nom prolongé) : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('Anne Marie')));
      expect(r.maskedText, isNot(contains('Jean Pierre')));
      expect(r.maskedText, isNot(contains(mot)), reason: r.maskedText);
    });
  }
}
