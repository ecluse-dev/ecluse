/// P2-1024 (`agent/specs/P2-1019.md`, tâches C et E) : masquage étendu des
/// communes et des pays, éteint par défaut. Tout est inventé.
library;

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _communes = {FamilleEtendue.communes};
const _pays = {FamilleEtendue.pays};

Future<RedactResult> _masque(String texte, Set<FamilleEtendue> etendu) async {
  final r = await Ecluse.redact(texte, etendu: etendu);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte,
      reason: 'restauration inexacte');
  return r;
}

Iterable<String> _lieux(RedactResult r) =>
    r.entities.where((e) => e.type == EntityType.lieu).map((e) => e.value);

void main() {
  group('communes masquées', () {
    for (final (texte, valeur) in const [
      ('Visite prévue à Ornans demain.', 'Ornans'),
      ('Le car part de Pontarlier tôt.', 'Pontarlier'),
      ('Route vers Morteau coupée.', 'Morteau'),
      ('Elle vient d’Audincourt chaque semaine.', 'Audincourt'),
      ('Stage près de Saint-Vit en avril.', 'Saint-Vit'),
      ('Signé à La Rochelle ce jour.', 'La Rochelle'),
      ('Accueil à Lons-le-Saunier ouvert.', 'Lons-le-Saunier'),
      ('Courrier reçu à la mairie de Baume-les-Dames.', 'Baume-les-Dames'),
      ('Adressé à 25300 Pontarlier Cedex.', 'Pontarlier'),
      ('DÉPART À MORTEAU REPORTÉ.', 'MORTEAU'),
    ]) {
      test('$texte → $valeur', () async {
        final r = await _masque(texte, _communes);
        expect(r.maskedText, isNot(contains(valeur)), reason: r.maskedText);
      });
    }
  });

  group('communes : mots laissés', () {
    for (final texte in const [
      'Secteur Ornans à revoir.',
      'Ornans reste fermé.',
      'Le bilan est prévu au mois de Mars.',
      'Point à Noter pour la réunion.',
      'La fiche de Synthèse est prête.',
      'Il a Grand faim ce soir.',
      'Merci à Dole Martin pour son aide.',
      'CRISE D\'ANGOISSE EN FIN DE SOIRÉE.',
      'CHANGEMENT DE CHAMBRE DEMANDÉ.',
      'MME X N\'A PAS REÇU SON BULLETIN.',
      'COMPTE RENDU DE LA REUNION BUDGET.',
    ]) {
      test(texte, () async {
        expect(_lieux(await _masque(texte, _communes)), isEmpty);
      });
    }
  });

  group('pays masqués', () {
    for (final (texte, valeur) in const [
      ('Né en Algérie, arrivé enfant.', 'Algérie'),
      ('Retour du Portugal lundi.', 'Portugal'),
      ('Famille installée aux États-Unis.', 'États-Unis'),
      ('Il vient de Côte d\'Ivoire.', 'Côte d\'Ivoire'),
      ('Elle est née en Guinée équatoriale.', 'Guinée équatoriale'),
      ('Passeport du Mali présenté.', 'Mali'),
      ('NÉ AU MAROC EN 1950.', 'MAROC'),
      ('NÉ EN ALGERIE EN 1950.', 'ALGERIE'),
    ]) {
      test('$texte → $valeur', () async {
        final r = await _masque(texte, _pays);
        expect(_lieux(r), contains(valeur), reason: r.maskedText);
      });
    }
  });

  // « Israël » est aussi un prénom : depuis P2-1009, il est masqué comme un nom,
  // option éteinte ou allumée. Le type change, rien ne reste lisible.
  test('un pays qui est aussi un prénom reste masqué', () async {
    final r = await _masque('Il part en Israël bientôt.', _pays);
    expect(r.maskedText, isNot(contains('Israël')));
  });

  test('« île Maurice » est lue comme un pays, « Maurice » seul non', () {
    const d = PaysDetector();
    expect(d.detect('Voyage à l’île Maurice.').single.value, 'Maurice');
    expect(d.detect('Maurice a bien dormi.'), isEmpty);
  });

  group('pays : mots laissés', () {
    for (final texte in const [
      'Maurice a bien dormi.',
      'Dominique passe cet après-midi.',
      'La dinde sera servie à midi.',
      'Menu algérien apprécié.',
      'Rendez-vous rue du Canada.',
      'Réunion en salle Sénégal.',
      'Atelier au square d\'Italie.',
      'Elle travaille pour France Travail.',
    ]) {
      test(texte, () async {
        expect(_lieux(await _masque(texte, _pays)), isEmpty);
      });
    }
  });

  test('option éteinte : ni commune ni pays masqué', () async {
    const texte = 'Visite à Ornans, retour du Portugal.';
    expect(_lieux(await _masque(texte, const {})), isEmpty);
  });

  test('un « [LIEU_1] » déjà écrit ne reçoit pas le même jeton', () async {
    const texte = 'Le modèle a écrit [LIEU_1] ; visite à Ornans.';
    final r = await _masque(texte, _communes);
    expect(r.maskedText, isNot(contains('[LIEU_1] ;')));
    expect(r.maskedText, contains('[LIEU_'));
  });

  test('le journal d\'audit porte le type « lieu » et reste intact', () async {
    final sink = InMemoryAuditSink();
    final journal =
        JournalAudit(sink: sink, horloge: () => DateTime.utc(2026, 12, 23));
    await Ecluse.redact('Visite à Ornans.',
        etendu: _communes, journal: journal);
    expect(sink.entries.single.counts, {'lieu': 1});
    expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
  });

  test('longue liste de lieux : le temps reste borné', () async {
    final texte = 'à Ornans, du Portugal, ' * 2000;
    final chrono = Stopwatch()..start();
    const CommuneDetector().detect(texte);
    const PaysDetector().detect(texte);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 3)));
  });
}
