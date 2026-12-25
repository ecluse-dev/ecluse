import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Décision 305, sonde de #1705 : « côté G. DOS Calé » passait pour un nom, et
/// un numéro de chambre laissait « J. von Hartzen » en clair.
void main() {
  Future<String> masque(String t, {Dossier? d}) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  test('côté du corps devant « DOS » : rien n’est masqué', () async {
    for (final t in [
      'Appui côté G. DOS Calé.',
      'Escarre hanche D. DOS Rougeur persistante.',
      'Patch épaule G. DOS Retiré.',
      'Plaie flanc D. DOS Propre.',
      'Côté G. Dos Intact.',
      'Voir B. ten GIR 2',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('numéro ou document devant l’initiale : le nom est masqué', () async {
    for (final devant in ['Chambre 12', 'Lit 4', 'Dossier', 'Fiche']) {
      for (final nom in ['J. von Hartzen', 'K. van Quorvaux', 'J. da Brumel']) {
        final m = await masque('$devant $nom');
        expect(m, isNot(contains(nom.split(' ').last)), reason: m);
      }
    }
    expect(await masque('Vu J. dos Quorvaux'), isNot(contains('Quorvaux')));
    expect(await masque('Salle B. ter Besançon'), 'Salle B. ter Besançon');
  });

  // Sonde de #1717.
  test('métier derrière un lien de parenté : l’état civil et le nom déclaré',
      () async {
    for (final metier in ['FLEURISTE', 'CHAUFFEUR', 'BANQUIER']) {
      expect(await masque('SON FILS $metier APPELLE.'),
          'SON FILS $metier APPELLE.');
      for (final etat in ['NÉE', 'NEE', 'ÉPOUSE', 'VEUVE']) {
        final d = Dossier();
        final t = 'SA SŒUR $metier, $etat ZAVRILLEC.';
        expect(await masque(t, d: d), isNot(contains('ZAVRILLEC')), reason: t);
        expect(await masque('Appel de ZAVRILLEC ce soir.', d: d),
            isNot(contains('ZAVRILLEC')));
      }
      expect(await masque('Résident : $metier\nSA SŒUR $metier APPELLE.'),
          isNot(contains(metier)));
    }
  });
}
