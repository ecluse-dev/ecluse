import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-914 (suite de P2-877, sonde de #1403) : derrière un prénom connu du seul
/// fichier de l'INSEE, « Née », « Âgé » et les participes du soin et du
/// dossier étaient pris pour un patronyme. Noms synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('« Né », « Âgé » devant une date ou un âge : participe', () {
    final cas = {
      'Solène Née le 03/04/1961.': '[NOM_1] Née le [DATE_NAISSANCE_1].',
      'Solène Né le 2 mai 1950.': '[NOM_1] Né le [DATE_NAISSANCE_1].',
      'Josiane Née\u00A0le\u00A003/04/1961.':
          '[NOM_1] Née\u00A0le\u00A0[DATE_NAISSANCE_1].',
    };
    cas.forEach((texte, attendu) {
      test(texte, () async => expect(await masque(texte), attendu));
    });

    for (final texte in [
      'Solène Née en 1950.',
      'Solène Née le : à compléter.',
      'Josiane Née à Besançon le 3 avril.',
      'Solène Âgée de 82 ans.',
      'Josiane Agé de 7 mois.',
      'Solène Âgée de\u00A082\u00A0ans.',
    ]) {
      test(texte, () async {
        final mot = texte.split(RegExp('[ \u00A0]'))[1];
        expect(await masque(texte), startsWith('[NOM_1] $mot'));
      });
    }
  });

  group('patronymes « Née », « Né », « Âgé » sans ce contexte : masqués', () {
    for (final texte in [
      'Vu Solène Née ce matin.',
      'Vu Solène Né, chambre 4.',
      'Vu Josiane Âgée hier.',
      'Vu Solène Née à 14 h.',
      'Vu Solène Née le mardi.',
      'Vu Solène NÉE le 03/04.',
      'Vu Solène Née en chambre.',
      'Vu Solène Âgée de service.',
      'Vu Solène Née, née le 12/03/1938.',
    ]) {
      test(texte,
          () async => expect(await masque(texte), startsWith('Vu [NOM_1]')));
    }
  });

  group('participes du soin et du dossier : lisibles, prénom masqué', () {
    for (final mot in [
      'Apaisé',
      'Prostrée',
      'Constipée',
      'Allongée',
      'Perfusés',
      'Clôturé',
      'Prolongé',
      'Arrêté',
      'Validée',
      'Signée',
      'Archivé',
      'Annulée',
    ]) {
      test(mot, () async {
        expect(await masque('Solène $mot ce matin.'), '[NOM_1] $mot ce matin.');
      });
    }
  });

  // Ces formes sont des patronymes du fichier de l'INSEE : on préfère masquer.
  group('participes qui sont aussi des patronymes : toujours masqués', () {
    for (final mot in ['Validé', 'Signé', 'Allongé', 'Levé', 'Couché']) {
      test(mot, () async {
        expect(await masque('Vu Solène $mot.'), 'Vu [NOM_1].');
      });
    }
  });
}
