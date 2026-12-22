import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// P2-456 (décision 85, une seule règle) : un mot capitalisé collé derrière un
/// patronyme à particule en capitales (« Claire LE FORT Dupont ») restait en
/// clair, identique sur `main`. Le mot est masqué comme entité SÉPARÉE (jamais
/// fusionnée avec le nom : l'état de dossier de `main` reste celui de `main`),
/// et seulement quand il peut être un nom (aucun mot d'usage, de début de phrase
/// ni de grande commune). Données synthétiques ; chemin mesuré : `Ecluse.redact`
/// puis `restore`.
void main() {
  Future<void> masque(String texte, String mot) async {
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains(mot)), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  Future<void> intact(String texte, String mot) async {
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, contains(mot), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  group('mot capitalisé derrière un patronyme à particule : masqué', () {
    for (final (texte, mot) in const [
      ('Claire LE FORT Dupont a été admise hier.', 'Dupont'),
      ('Mme Claire LE FORT Dupont est venue.', 'Dupont'),
      ('Claire DE FABRE Dupont a appelé.', 'Dupont'),
      ('Claire DE LA ROCHE Dupont a appelé.', 'Dupont'),
      ('Claire VAN DER BERG Dubois est sortie.', 'Dubois'),
      ('Claire DU BOIS Dupont est sortie.', 'Dupont'),
      ('Julien LE GALL Dupont est parti.', 'Dupont'),
      ('Claire LE FORT\tDupont est venue.', 'Dupont'),
      ('Claire LE FORT  Dupont est venue.', 'Dupont'),
      ('Claire LE FORT Dupont', 'Dupont'),
      ('Admise le 3 mars, Claire LE FORT Dupont rentre.', 'Dupont'),
      ('Claire LE FORT Dupont. Elle rentre.', 'Dupont'),
      ('Claire LE FORT Dupont et Jean MARTIN.', 'Dupont'),
    ]) {
      test(texte, () => masque(texte, mot));
    }
  });

  // P2-913 : « Paris » et « Elle » sont des prénoms de l'INSEE, et la lecture
  // « LE FORT Elle » est un candidat de nom (« LE FORT Elle est venue. » est
  // masqué en entier). Écartée par chevauchement, elle laissait ces mots
  // lisibles par hasard ; ce qu'elle couvrait reste désormais couvert. Coût
  // connu, à arbitrer.
  group('mot lu comme prénom derrière un patronyme à particule : couvert', () {
    for (final (texte, mot) in const [
      ('Claire LE FORT Paris est belle.', 'Paris'),
      ('Claire LE FORT Elle est venue.', 'Elle'),
    ]) {
      test(texte, () => masque(texte, mot));
    }
  });

  group('témoins : ce qui n\'est pas un nom reste lisible', () {
    for (final (texte, mot) in const [
      ('Claire LE FORT Je vais bien.', 'Je'),
      ('Claire LE FORT Bonjour à tous.', 'Bonjour'),
      ('Claire LE FORT Hier soir.', 'Hier'),
      ('Claire LE FORT Madame est venue.', 'Madame'),
      ('Claire LE FORT Merci beaucoup.', 'Merci'),
      ('Claire LE FORT Pour info.', 'Pour'),
      // Ni virgule, ni saut de ligne : le mot n'est pas « collé ».
      ('Claire LE FORT, Dupont arrive.', 'Dupont'),
      ('Claire LE FORT\nDupont arrive.', 'Dupont'),
    ]) {
      test(texte.replaceAll('\n', '⏎'), () => intact(texte, mot));
    }
  });

  // Additivité : empans que `main` masquait, relevés sur `main`. La tête doit
  // masquer au moins ces caractères (leçon de #793).
  const masquesParMain = <(String, List<(int, int)>)>[
    ('Claire LE FORT Clinique Saint-Jean admise.', [(0, 14), (15, 34)]),
    ('Claire LE FORT Résidence Les Tilleuls.', [(0, 14), (15, 37)]),
    ('Claire LE FORT 12 rue de la Paix 70000 Vesoul', [(0, 14), (15, 45)]),
    ('Claire LE FORT Dupont-Martin est venue.', [(0, 14), (15, 28)]),
    ('Claire DE FABRE Martin a appelé.', [(0, 15), (16, 22)]),
    ('Claire DE FABRE Lambert a appelé.', [(0, 15), (16, 23)]),
    ('Claire LE FORT Dupont Bernard est venue.', [(0, 14), (15, 29)]),
    ('Claire LE FORT Dupont et Jean MARTIN.', [(0, 14), (25, 36)]),
    ('Claire LE FORT Dupont a été admise hier.', [(0, 14)]),
    ('Mme Claire LE FORT Dupont est venue.', [(0, 18)]),
  ];
  group('additif : tout ce que main masquait reste masqué', () {
    for (final (texte, empans) in masquesParMain) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        final couvert = List<bool>.filled(texte.length, false);
        for (final e in r.entities) {
          for (var i = e.start; i < e.end; i++) {
            couvert[i] = true;
          }
        }
        for (final (a, b) in empans) {
          for (var i = a; i < b; i++) {
            expect(couvert[i], isTrue,
                reason: 'caractère $i démasqué : ${r.maskedText}');
          }
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  test('coût linéaire : « Claire LE FORT Dupont » répété', () async {
    await expectCroissanceLineaire((k) async {
      final t = 'Claire LE FORT Dupont a signé. ' * k;
      final r = await Ecluse.redact(t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }, n: 300);
  });
}
