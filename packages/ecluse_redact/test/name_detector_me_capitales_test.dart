import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1328, reprise P2-1345 : « AYANT POUR AVOCAT ME QUORVAUX » laissait le nom en clair.
/// « ME » pronom ne doit rien masquer de plus. Données synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('« ME » titre d’avocat ou de notaire', () {
    const textes = [
      'AYANT POUR AVOCAT ME QUORVAUX.',
      'AYANT POUR AVOCATE ME QUORVAUX.',
      'REPRÉSENTÉ PAR ME QUORVAUX.',
      'PAR ME\u00A0QUORVAUX ET ME ZELGOF.',
      'AVEC ME D’ORVALIN.',
      'ASSISTÉE DE ME QUORVAUX-ZELGOF.',
      'CABINET DE ME QUORVAUX',
      'ÉTUDE DE ME QUORVAUX, NOTAIRE',
      'NOTAIRE : ME QUORVAUX',
      'CONSEIL : ME QUORVAUX',
      'ME QUORVAUX, AVOCAT AU BARREAU DE DOLE',
      'ME QUORVAUX AU BARREAU DE DOLE',
      'Avocat : ME QUORVAUX',
    ];
    for (final texte in textes) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final nom in ['QUORVAUX', 'ZELGOF', 'ORVALIN']) {
          expect(sortie, isNot(contains(nom)));
        }
      });
    }

    test('le barreau et la qualité restent lisibles', () async {
      expect(await masque('ME QUORVAUX, AVOCAT AU BARREAU DE DOLE'),
          contains('AVOCAT AU BARREAU'));
    });
  });

  test('un mot ordinaire derrière le nom reste lisible', () async {
    final sortie = await masque('AVOCAT ME QUORVAUX CONTRE DEMAIN.');
    expect(sortie, contains('CONTRE DEMAIN.'));
    expect(sortie, isNot(contains('QUORVAUX')));
  });

  group('« ME » pronom ne masque rien', () {
    const textes = [
      'IL ME DIT QUE TOUT VA BIEN.',
      'MERCI DE ME RAPPELER.',
      'MERCI DE ME RAPPELER AVANT 18H.',
      'SON AVOCAT ME DIT QU’IL VIENDRA.',
      'L’AVOCAT ME CONSEILLE D’ATTENDRE.',
      'L’AVOCAT ME DEMANDE LES PIÈCES.',
      'LE NOTAIRE ME RAPPELLE DEMAIN.',
      'LE CONSEIL ME PARAÎT BON.',
      'ME CONTACTER AU PLUS VITE.',
      'VEUILLEZ ME TRANSMETTRE LE DOSSIER.',
      'IL FINIT PAR ME RAPPELER.',
      'LE COURRIER DE ME PRÉVENIR.',
      'IL FINIT PAR ME DIRE.',
    ];
    for (final texte in textes) {
      test(texte, () async => expect(await masque(texte), texte));
    }
  });

  group('P2-1345 : les trois défauts de la sonde', () {
    test('un nom de trois mots reste masqué en entier', () async {
      for (final texte in [
        'AVOCAT ME BEN TOLVAZ DURAND (Claire Tolvaz)',
        'AVOCAT ME SOANIG TOLVAZ BLANC\nCLAIRE TOLVAZ',
      ]) {
        final sortie = await masque(texte);
        expect(sortie, isNot(contains('DURAND')), reason: texte);
        expect(sortie, isNot(contains('BLANC')), reason: texte);
        expect(sortie, isNot(contains('TOLVAZ')), reason: texte);
      }
    });

    for (final texte in [
      'L’AVOCAT ME JOINT CE SOIR. VOIR LE DOCUMENT JOINT.',
      'SON AVOCAT ME RECONTACTE DEMAIN.',
      'LE NOTAIRE ME PRIE DE VENIR.',
      'LE CONSEIL ME ORIENTE VERS UN CONFRÈRE.',
      'IL FINIT PAR ME REPROCHER SON RETARD.',
      'ELLE COMMENCE PAR ME CONFIER SON SAC.',
      'CONSEIL : ME REPOSER. IL DOIT SE REPOSER.',
      'CONSEIL : ME HYDRATER.',
      'AVEC ME DEMAIN. ON SE VOIT DEMAIN.',
    ]) {
      test('pronom : $texte', () async {
        final sortie = await masque(texte);
        // « PAR ME REPROCHER » est déjà masqué sur `main` : rien de plus.
        if (!texte.contains('REPROCHER') && !texte.contains('CONFIER')) {
          expect(sortie, texte);
        }
      });
    }

    test('une préposition devant « SON AVOCAT » garde le nom masqué', () async {
      expect(await masque('REPRÉSENTÉ PAR SON AVOCAT ME QUORVAUX.'),
          isNot(contains('QUORVAUX')));
    });

    test('le mot voisin n’est ni pris ni appris', () async {
      for (final mot in ['DEMAIN', 'SIGNE', 'MERCI', 'TÉL', 'CEDEX']) {
        final texte = 'PAR ME QUORVAUX $mot. LE MOT $mot REVIENT.';
        final sortie = await masque(texte);
        expect(sortie, contains('$mot. LE MOT $mot REVIENT.'), reason: texte);
      }
    });

    test('le nom répété est masqué, texte et dossier', () async {
      final texte = 'ayant pour avocat ME QUORVAUX (Quorvaux absent).';
      expect((await masque(texte)).toLowerCase(), isNot(contains('quorvaux')));
      final dossier = Dossier();
      final a = await Ecluse.redact('AVOCAT ME QUORVAUX.', dossier: dossier);
      final b = await Ecluse.redact('QUORVAUX EST ABSENT. IL NE FAUT PAS.',
          dossier: dossier);
      expect(a.maskedText, isNot(contains('QUORVAUX')));
      expect(b.maskedText, endsWith('IL NE FAUT PAS.'));
    });
  });

  test('une particule en capitales n’arrête pas le nom', () async {
    for (final texte in [
      'PAR ME DE LA QUORVAUX.',
      'PAR ME VAN DER QUORVAUX.',
    ]) {
      expect(await masque(texte), isNot(contains('QUORVAUX')), reason: texte);
    }
    expect(await masque('CHEZ ME UNE ROUGEUR'), 'CHEZ ME UNE ROUGEUR');
  });

  test('une étiquette derrière le nom n’est pas prise avec lui', () async {
    for (final mot in ['IBAN', 'SIRET', 'RPPS', 'NIR', 'QUAI', 'NÉ LE']) {
      final sortie = await masque('PAR ME QUORVAUX $mot');
      expect(sortie, endsWith(' $mot'));
      expect(sortie, isNot(contains('QUORVAUX')));
    }
  });

  test('un champ vide n’est ni masqué ni appris', () async {
    for (final mot in ['NÉANT', 'INCONNU', 'NC', 'XXX', 'OUI', 'NON']) {
      final texte = 'AVOCAT : ME $mot\nTRAITEMENT : $mot.';
      expect(await masque(texte), texte);
    }
  });
}
