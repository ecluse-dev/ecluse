import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1672 : « p.nom @ domaine.fr » et « p.nom [@] domaine.fr » partaient en
/// clair pour tout ou partie (mesure P2-1660, 200 sur 200). Données
/// synthétiques.
void main() {
  /// Ce que reçoit le LLM, restauration vérifiée.
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  Future<List<String>> courriels(String texte) async => [
        for (final e in await Ecluse.detect(texte))
          if (e.type.name == 'email') e.value,
      ];

  group('plus rien de l\'adresse en clair', () {
    for (final adresse in [
      'p.zelgof @ exemple.fr',
      'p.zelgof\u00A0@\u00A0exemple.fr',
      'p.zelgof\u202F@\u202Fexemple.fr',
      'p.zelgof  @  exemple.fr',
      'P.ZELGOF @ EXEMPLE.FR',
      'p.zelgof [@] exemple.fr',
      'p.zelgof[@]exemple.fr',
      'p.zelgof\u00A0[@]\u00A0exemple.fr',
      'p.zelgof (@) mail.exemple.fr',
      'hélène.morvaux @ exemple.fr',
      'quorvaux @ exemple.fr',
    ]) {
      test(adresse, () async {
        final lu = (await masque('Écrire à $adresse.')).toLowerCase();
        for (final morceau in ['zelgof', 'morvaux', 'quorvaux', 'exemple']) {
          expect(lu, isNot(contains(morceau)));
        }
      });
    }

    test('le courriel part du signe', () async {
      expect(await courriels('p.zelgof @ exemple.fr'), ['@ exemple.fr']);
    });
  });

  test('le nom devant l\'adresse reste appris par le dossier', () async {
    final d = Dossier();
    await Ecluse.redact('Mme Zelgof Morvaux @ exemple.fr', dossier: d);
    final r = await Ecluse.redact('Morvaux dort.', dossier: d);
    expect(r.maskedText, isNot(contains('Morvaux')));
  });

  group('rejets', () {
    for (final texte in [
      'Rdv @ 14 h',
      'Rdv @ 14.30',
      'Réunion @ B.Martin',
      'Réunion @ salle 3. Merci.',
      'Stock : 3 @ 2,50 €',
      'Merci @ tous.Bonne soirée',
      'p.zelgof @\n\nexemple.fr',
    ]) {
      test(texte, () async => expect(await courriels(texte), isEmpty));
    }
  });

  // Sonde de #2360 : « .DURAND » pris pour une extension retirait le patronyme
  // au détecteur de noms, et le dossier ne l'apprenait plus.
  group('un patronyme collé par un point reste appris du dossier', () {
    for (final (premiere, seconde, nom) in [
      ('Réunion @ salle.DURAND Paul', 'Voir avec DURAND ce soir.', 'DURAND'),
      ('p.zelgof @ exemple.fr.DURAND Paul', 'Repas : DURAND mange.', 'DURAND'),
      ('Rdv [@] accueil.QUORVAUX Lucien', 'Quorvaux est calme.', 'Quorvaux'),
      ('Point @ 14h.DURAND Paul absent', 'DURAND dort.', 'DURAND'),
    ]) {
      test(premiere, () async {
        final dossier = Dossier();
        await Ecluse.redact(premiere, dossier: dossier);
        final r = await Ecluse.redact(seconde, dossier: dossier);
        expect(r.maskedText, isNot(contains(nom)));
      });
    }
  });

  // Deuxième sonde de #2360 : un mot en minuscules derrière un point sans blanc
  // était pris pour une extension, et le nom qui le suit n'était plus appris.
  group('un mot derrière un point n\'est pas une extension', () {
    for (final (premiere, restes) in [
      ('Réunion @ bureau.monsieur Zelgof', ''),
      ('Réunion @ bureau.madame Zelgof', ''),
      ('Réunion @ bureau.mademoiselle Zelgof', ''),
      ('p.quorvaux @ exemple.fr.monsieur Zelgof', 'exemple'),
      ('Écrire à x.y [@] exemple.fr.madame Zelgof', 'exemple'),
    ]) {
      test(premiere, () async {
        final dossier = Dossier();
        final un = await Ecluse.redact(premiere, dossier: dossier);
        expect(un.maskedText, isNot(contains('Zelgof')));
        if (restes.isNotEmpty) {
          expect(un.maskedText, isNot(contains(restes)));
        }
        expect(Ecluse.restore(un.maskedText, un.mapping), premiere);
        final deux = await Ecluse.redact('Zelgof dort.', dossier: dossier);
        expect(deux.maskedText, isNot(contains('Zelgof')));
      });
    }

    test('une extension hors de la liste n\'est pas lue', () async {
      expect(await courriels('Merci @ tous.bien reçu'), isEmpty);
      expect(await courriels('Réunion @ salle.de repos'), isEmpty);
    });
  });
}
