import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-803 (fiche du § 5 de `agent/specs/P2-802.md`) : un sigle d'établissement
/// écrit avec la seule initiale capitale (« Esat du Val ») laissait le nom de
/// l'établissement en clair, alors que « ESAT du Val » était masqué (619 phrases
/// sur 660 contre 0 sur 660). Textes synthétiques ; chemin mesuré :
/// `Ecluse.redact` (ce que reçoit le LLM).
void main() {
  group('sigle à initiale capitale + nom : l\'établissement est masqué', () {
    for (final (texte, reste) in <(String, String)>[
      ('Dossier de Marie Vasseur, Esat du Val, 25000 Besançon.', 'Val'),
      ('Mme Vasseur, Ehpad Les Tilleuls, est suivie depuis mars.', 'Tilleuls'),
      (
        "Elle est accompagnée à l'Itep Les Hirondelles depuis mars.",
        'Hirondelles'
      ),
      ('Établissement : Ssiad Horizon', 'Horizon'),
      ('Ime Les Glycines, 70000 Vesoul.', 'Glycines'),
      ('Suivi par le Savs Clos Fleuri depuis 2024.', 'Fleuri'),
      ('Orientée vers le Samsah Rochebrune.', 'Rochebrune'),
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(reste)), reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('un prénom homonyme reste un nom', () {
    for (final texte in [
      'Dossier de Esat Kaya, à classer.',
      'Dossier de Saad Benali, à classer.',
      'Mme Esat Kaya est suivie depuis mars.',
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.entities.any((e) => e.type == EntityType.nom), isTrue);
        expect(
            r.entities.any((e) => e.type == EntityType.etablissement), isFalse,
            reason: 'le nom doit rester typé nom');
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('rien de ce que main masque ne devient lisible (additivité)', () {
    for (final texte in [
      'Mme Claire Martin Cmp Les Tilleuls, suivie hier.',
      'Dossier de Léa Savs Les Tilleuls.',
      'Dossier de Marie Vasseur, Esat du Val, 25000 Besançon, tél 06 39 98 94 66.',
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        // Les identifiants voisins gardent leur type et restent masqués.
        expect(r.maskedText, isNot(contains('06 39 98 94 66')));
        expect(r.maskedText, isNot(contains('25000')));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('emplois génériques : la lecture de main ne change pas', () {
    for (final texte in [
      'Le mas est vendu. Une maison.',
      'Il avait dit non. Had gone.',
      'Le centre est fermé.',
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, texte);
      });
    }
  });

  // Reprise de la sonde de #1297 (décision 220) : un nom de personne masqué par
  // `main` ne sort jamais en clair parce qu'un sigle à initiale capitale le
  // touche. Textes synthétiques ; « ⍽ » = espace insécable.
  group('un nom masqué par main le reste (sonde de #1297)', () {
    const nb = '\u00A0';
    for (final (texte, reste) in <(String, List<String>)>[
      ('Souleymane Aubry-Ehpad Les Tilleuls depuis mars.', ['Aubry']),
      ('Souleymane Aubry\u2019Cmp du Val depuis mars.', ['Aubry']),
      ("Souleymane Aubry'Ime Horizon depuis mars.", ['Aubry']),
      ('Dossier de Karim Benali Durand-Ssiad Clos Fleuri', ['Durand']),
      ('Leïla Kaya Perrot-Ime Horizon depuis mars.', ['Perrot', 'Kaya']),
      ('Ehpad Les Tilleuls${nb}Souleymane Aubry', ['Souleymane', 'Aubry']),
      ('Cmp du Val${nb}Saad Benali, né le 12/03/1950', ['Benali']),
      ('Suivi Ssiad Clos Fleuri${nb}Saad VASSEUR depuis mars.', ['VASSEUR']),
      ('Ime Horizon${nb}Esat Kaya, né le 12/03/1950', ['Kaya']),
      ('Ime Horizon\u202FEsat Kaya, né le 12/03/1950', ['Kaya']),
      ("Foyer Les Lilas\u2019M. Mas M. Mas d'Aubigny", ['Aubigny']),
      ('Dossier de M. Mas, né le 12/03/1950.', ['Mas']),
      ('Dossier de Esat Kaya${nb}Saad Clos Fleuri, né le 12/03/1950', ['Kaya']),
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        for (final mot in reste) {
          expect(r.maskedText, isNot(contains(mot)), reason: texte);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }

    test("une élision reste lue : « à l'Esat du Val »", () async {
      const texte = "Elle travaille à l'Esat du Val depuis mars.";
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('Val')));
    });
  });
}
