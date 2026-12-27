import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1423 : la prose à virgules n’est plus refusée comme un tableau, sans
/// lever le refus des listes sans en-tête (sonde de #1965). Tout est inventé.
void main() {
  group('la prose qui le montre n’est plus refusée', () {
    const textes = {
      'solde de tout compte':
          'Je soussigné Julien Vastrelambert, né le 03/04/1980,\n'
              'demeurant 12 rue Pasteur, 39100 Dole, numéro 42,\n'
              'reconnais avoir reçu la somme de 1 240,00 euros par virement.',
      'sous un titre': 'REÇU POUR SOLDE DE TOUT COMPTE\n'
          'Je soussigné Julien Vastrelambert, né le 03/04/1980,\n'
          'demeurant 12 rue des lilas, 39100 Dole, numéro 42,\n'
          'reconnais avoir reçu la somme due.',
      'féminin': 'Je soussignée Julie Quorvaudelmas, née le 05/06/1975,\n'
          'demeurant à Dole, au numéro 3, rue Pasteur,\n'
          'atteste sur l’honneur que les faits sont exacts.',
      'demeurant seul': 'Monsieur Julien Vastrelambert, né le 03/04/1980,\n'
          'demeurant à Dole, de nationalité française, sans emploi,\n'
          'est engagé à compter de ce jour.',
    };
    for (final MapEntry(key: cas, value: texte) in textes.entries) {
      test(cas, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains('Vastrelambert')));
        expect(r.maskedText, isNot(contains('Quorvaudelmas')));
        expect(r.maskedText, isNot(contains(RegExp('03/04/1980|05/06/1975'))));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('les listes de la sonde de #1965 restent refusées', () {
    const listes = [
      'VASTRELAMBERT, né le 03/04/1950, chambre 36,\nQuorvaudelmas, née 05/06/1951, chambre 5,\nPelloridourgne, chambre 7,',
      'VASTRELAMBERT, né le 03/04/1950, chambre 36,\nQuorvaudelmas, née en 1951, chambre 5,\nPelloridourgne, chambre 7,',
      'VASTRELAMBERT, né le 03/04/1950, chambre 36,\nQuorvaudelmas, née le 5 juin 1951, chambre 5,\nPelloridourgne, chambre 7,',
      'VASTRELAMBERT, né le 03/04/1950, chambre 36,\nQuorvaudelmas, 81 ans, chambre 5,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, GIR 2, chambre 5,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, 81 ans, chambre 5,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, née en 1951, chambre 5,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, née 05/06/1951, chambre 5,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, née le 5 juin 1951, chambre 5,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, âgée de 81 ans, chambre 5,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, régime mixé, chambre 5,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, Née le : 5 juin 1951, chambre 5,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, (née en 1951), chambre 5,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, veuve, chambre 5,\nPelloridourgne, chambre 7,',
      'VASTRELAMBERT, née le 03/04/1950, chambre 36,\nQUORVAUDELMAS, GIR 2, chambre 5,\nPELLORIDOURGNE, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, chambre 5, née le 05/06/1951,\nPelloridourgne, chambre 7,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, GIR 3, chambre 5,\nPelloridourgne, chambre 7,\nDrouvichevrier, né le 09/10/1953, chambre 3,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, GIR 3, chambre 5,\nPelloridourgne,\nDrouvichevrier, 09/10/1953, chambre 3,',
      'Vastrelambert, né le 03/04/1950, chambre 36,\nQuorvaudelmas, GIR 3, chambre 5,\nPelloridourgne, "lit fenêtre, chambre 7,',
    ];
    for (var i = 0; i < listes.length; i++) {
      test('cas ${i + 1}', () {
        expect(() => Ecluse.redact(listes[i]),
            throwsA(isA<TableauAmbiguException>()));
      });
    }
  });

  group('dans le doute, le refus reste', () {
    // Deux rangs de trois cellules puis un de deux : la forme que `main`
    // refuse. Chaque cas ne manque qu'à une condition.
    const debut = 'Je soussigné Julien Vastrelambert, né le 03/04/1950,\n';
    const fin = '\nau même endroit,';
    const doutes = {
      'un rang qui commence par une majuscule':
          '${debut}Quorvaudelmas, 39100 Dole,$fin',
      'une liste numérotée': '${debut}2. quorvaudelmas, 39100 Dole,$fin',
      'deux mots à majuscule':
          '${debut}chez Julie Quorvaudelmas, 39100 Dole,$fin',
      'une date': '${debut}depuis le 05/06/2001, 39100 Dole,$fin',
      'une naissance': '${debut}sa sœur née ici, 39100 Dole,$fin',
      'des rangs au-dessus':
          'Quorvaudelmas, chambre 5,\n${debut}demeurant ici, 39100 Dole,$fin',
      'aucun mot de prose': 'Vastrelambert, né le 03/04/1950,\n'
          'quorvaudelmas, 39100 Dole,$fin',
    };
    test('témoin : les mêmes rangs, en prose, passent', () async {
      final r = await Ecluse.redact('${debut}demeurant ici, 39100 Dole,$fin');
      expect(r.maskedText, isNot(contains('Vastrelambert')));
    });
    for (final MapEntry(key: cas, value: texte) in doutes.entries) {
      test(cas, () {
        expect(
            () => Ecluse.redact(texte), throwsA(isA<TableauAmbiguException>()));
      });
    }
  });

  group('un vrai tableau reste lu et refusé', () {
    for (final texte in [
      'Date de naissance;Chambre;Étage\n03/04/1980;12;2\n05/06/1975;14',
      'Nom;Né le 03/04/1980;Étage\nVastrelambert;12;2\nQuorvaudelmas;14',
    ]) {
      test(texte.split('\n').first, () {
        expect(
            () => Ecluse.redact(texte), throwsA(isA<TableauAmbiguException>()));
      });
    }
  });
}
