import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-462, reprise 3/5 (sonde sur #824, 3e passage) : la lecture finale est
/// l'UNION de la lecture de `main` et de la lecture d'établissement ajoutée.
/// Aucun caractère que `main` masque ne redevient lisible ; les familles
/// R-A à R-E de la sonde (voie, prénom après « NOM, », « M. Nom », sigle emboîté,
/// nom suivi d'un courriel) gardent la sortie de `main`. Données synthétiques ;
/// chemin mesuré : `Ecluse.redact` puis `restore`.
void main() {
  const nbsp = ' ';

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('R-E : « M. Nom » derrière le sigle et un mot : le nom reste masqué',
      () {
    for (final texte in [
      'Au CMP Vesoul M. Durand attend.',
      'Rendez-vous SAVS Vesoul M. Durand, né le 12/03/1950',
      'Au CMP Les Tilleuls M. MOREL attend.',
      'suivi au HAD${nbsp}Vesoul M. Durand.',
      'Le CMP Référent M. Durand',
      'Ce MECS Éducateur M. Morel',
      'LE CMP RÉFÉRENT M. DURAND',
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, isNot(contains('Durand')), reason: m);
        expect(m, isNot(contains('DURAND')), reason: m);
        expect(m, isNot(contains('Morel')), reason: m);
        expect(m, isNot(contains('MOREL')), reason: m);
        expect(m, contains('[NOM_1]'), reason: m);
      });
    }
  });

  group('R-B : « NOM, Prénom » derrière le sigle : le prénom reste masqué', () {
    for (final (texte, prenom) in [
      ('Rendez-vous SAVS Dupont, Léa, née le 12/03/1950', 'Léa'),
      ('Au SAMSAH DUPONT, Marie', 'Marie'),
      ('Le CATTP Dupont, Léa\n12 rue Pasteur, 70000 Vesoul', 'Léa'),
      ('SAMSAH${nbsp}Dupont, Marie', 'Marie'),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, isNot(contains(prenom)), reason: m);
        expect(m, isNot(contains('Dupont')), reason: m);
        expect(m, isNot(contains('DUPONT')), reason: m);
      });
    }
  });

  group('R-A : voie + mot-clé + guillemets à insécables : la voie reste', () {
    for (final texte in [
      '12 rue du Foyer «${nbsp}Les Tilleuls$nbsp», 70000 Vesoul',
      '3 avenue de la Clinique «${nbsp}Saint-Joseph$nbsp» 70000 Vesoul',
      'Il habite 5 place du Centre «${nbsp}Pasteur$nbsp» à Lure.',
      '7 allée du CMP «${nbsp}Les Tilleuls$nbsp», 70000 Vesoul',
      '12 rue du Lycée «${nbsp}Gérôme$nbsp», M. Paul Durand',
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, isNot(contains('rue du')), reason: m);
        expect(m, isNot(contains('avenue de la')), reason: m);
        expect(m, isNot(contains('place du')), reason: m);
        expect(m, isNot(contains('allée du')), reason: m);
        expect(m, isNot(contains('Durand')), reason: m);
        expect(m, isNot(contains('12 ')), reason: m);
      });
    }
  });

  group('R-D et R-C : sigle emboîté, nom suivi d\'un courriel', () {
    for (final (texte, mot) in [
      ('suivi au CMP${nbsp}CH Vesoul 03 84 75 12 40', 'Vesoul'),
      ('suivi au HAD${nbsp}IME Dole 9h', 'Dole'),
      ('12 rue du CMP${nbsp}Clinique Nord, 70000 Vesoul', 'Nord'),
      ('Dr CMP${nbsp}CH Vesoul', 'Vesoul'),
      ('AU CMP CLAIRE CLAIRE@EXEMPLE.FR', 'CLAIRE'),
      ('LE CATTP MARTIN MARTIN@EXEMPLE.FR', 'MARTIN'),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, isNot(contains(mot)), reason: m);
        expect(m, isNot(contains('EXEMPLE')), reason: m);
      });
    }
  });

  group(
      'une commune suivie d\'une donnée garde sa lecture (fuites '
      'réintroduites par la reprise 2/5)', () {
    for (final (texte, lieu) in [
      ('Le SAVS Vesoul 03 84 75 12 40', 'Vesoul'),
      ('Rendez-vous CMP Lure 9h', 'Lure'),
      ('Au CATTP Vesoul accueil@exemple.fr', 'Vesoul'),
      ('Le CMP Lure 9h30', 'Lure'),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, isNot(contains(lieu)), reason: m);
      });
    }
  });

  group('une étiquette suivie de sa donnée n\'est pas lue comme un lieu', () {
    for (final (texte, etiquette) in [
      ('Le SAVS Échéance 12/03/2026', 'Échéance'),
      ('Le SAVS Loyer 450 €', 'Loyer'),
      ('Le SAVS Domicile 12 rue Pasteur', 'Domicile'),
      ('Au CMP Matricule 123456', 'Matricule'),
      ('Au CMP Fermeture 17 h', 'Fermeture'),
      ('Le SAVS Contacts +33 3 84 75 12 40', 'Contacts'),
      ('Le CMP Site https://exemple.invalid/accueil', 'Site'),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, contains(etiquette), reason: m);
      });
    }
  });
}
