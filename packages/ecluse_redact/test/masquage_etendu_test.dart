/// P2-1023 (`agent/specs/P2-1019.md`, tâches A et B) : masquage étendu des
/// dates et des heures, éteint par défaut. Tout est inventé.
library;

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _tout = {FamilleEtendue.dates, FamilleEtendue.heures};

Future<RedactResult> _masque(String texte,
    [Set<FamilleEtendue> etendu = _tout]) async {
  final r = await Ecluse.redact(texte, etendu: etendu);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte,
      reason: 'restauration inexacte');
  return r;
}

void main() {
  group('heures masquées', () {
    for (final (texte, valeur) in const [
      ('Visite à 14h.', '14h'),
      ('Visite à 14 h 30.', '14 h 30'),
      ('Appel reçu, 11H45.', '11H45'),
      ('Départ 08:30 du service.', '08:30'),
      ('Relevé 14:05:12 au portail.', '14:05:12'),
      ('Réunion à 14 heures 30 en salle.', '14 heures 30'),
      ('On se voit à midi.', 'midi'),
      ('Ouvert de 8h à 12h.', '8h'),
      ('Ouvert de 8h à 12h.', '12h'),
      ('Créneau 8h-12h réservé.', '8h'),
      ('Créneau 8h-12h réservé.', '12h'),
    ]) {
      test('$texte → $valeur', () async {
        final r = await _masque(texte, const {FamilleEtendue.heures});
        expect(
            r.entities
                .where((e) => e.type == EntityType.heure)
                .map((e) => e.value),
            contains(valeur),
            reason: r.maskedText);
      });
    }
  });

  group('durées et mesures laissées', () {
    for (final texte in const [
      'Il y a 3 h de route.',
      'Il a attendu pendant 2 h sans rien.',
      'Surveillance toutes les 4 h.',
      'Astreinte 24h/24.',
      'Prévoir 2h de sport.',
      'La réunion a duré environ 3 heures.',
      'Score final 2:1.',
      'Retour sous 48h.',
    ]) {
      test(texte, () async {
        expect((await _masque(texte)).maskedText, texte);
      });
    }
  });

  group('dates masquées', () {
    for (final (texte, valeur) in const [
      ('Reçu le 12/03/2026 au secrétariat.', '12/03/2026'),
      ('Export du 2026-03-12 terminé.', '2026-03-12'),
      ('Bilan prévu le 12 mars.', '12 mars'),
      ('Contrat signé le 1er janvier 2026.', '1er janvier 2026'),
      ('Budget de mars 2026 validé.', 'mars 2026'),
      ('Absent du 3 au 7 février.', '3 au 7 février'),
      ('Appel le 12/03 au matin.', '12/03'),
      ('Appel le 5/10 au matin.', '5/10'),
      ('Échéance 05/10 à tenir.', '05/10'),
      ('Fin de période : 03/2026.', '03/2026'),
    ]) {
      test('$texte → $valeur', () async {
        final r = await _masque(texte, const {FamilleEtendue.dates});
        expect(
            r.entities
                .where((e) => e.type == EntityType.date)
                .map((e) => e.value),
            contains(valeur),
            reason: r.maskedText);
      });
    }
  });

  group('nombres qui ne sont pas des dates', () {
    for (final texte in const [
      'Douleur à 5/10 ce matin.',
      'Douleur EVA 10/10.',
      'Tension à 13/7 au repos.',
      'Il reste 1/4 du plateau.',
      'Chambres 14-15-16 à refaire.',
      'Mise à jour en version 12.03.01 installée.',
    ]) {
      test(texte, () async {
        expect((await _masque(texte)).maskedText, texte);
      });
    }
  });

  test('éteint par défaut : rien n\'est masqué', () async {
    const texte = 'Bilan le 12 mars à 14h30.';
    expect((await Ecluse.redact(texte)).maskedText, texte);
    expect(await Ecluse.detect(texte), isEmpty);
  });

  test('chaque famille ne masque qu\'elle', () async {
    const texte = 'Bilan le 12 mars à 14h30.';
    expect((await _masque(texte, const {FamilleEtendue.dates})).maskedText,
        'Bilan le [DATE_1] à 14h30.');
    expect((await _masque(texte, const {FamilleEtendue.heures})).maskedText,
        'Bilan le 12 mars à [HEURE_1].');
  });

  test('une date de naissance garde son type, option allumée', () async {
    const texte = 'Né le 12 mars 1951.';
    final sans = await Ecluse.redact(texte);
    final avec = await _masque(texte);
    expect(avec.maskedText, sans.maskedText);
    expect(avec.entities.single.type, EntityType.dateNaissance);
  });

  test('détection seule, aperçu et dossier partagent l\'option', () async {
    const texte = 'Bilan le 12/03/2026.';
    final vues = await Ecluse.detect(texte, etendu: _tout);
    expect(vues.map((e) => e.type), [EntityType.date]);
    final dossier = Dossier();
    final premier = await Ecluse.redact(texte, etendu: _tout, dossier: dossier);
    final second = await Ecluse.redact('Rappel du 12/03/2026.',
        etendu: _tout, dossier: dossier);
    expect(premier.maskedText, 'Bilan le [DATE_1].');
    expect(second.maskedText, 'Rappel du [DATE_1].');
    dossier.fermer();
  });

  test('un « [HEURE_1] » déjà écrit est protégé et rendu tel quel', () async {
    const texte = 'Le modèle a écrit [HEURE_1] et [DATE_1] ; vu à 14h.';
    final r = await _masque(texte);
    expect(r.maskedText, isNot(contains('[HEURE_1] et [DATE_1]')));
    expect(r.maskedText, contains('[HEURE_'));
  });

  test('le journal d\'audit porte les nouveaux types et reste intact',
      () async {
    final sink = InMemoryAuditSink();
    final journal =
        JournalAudit(sink: sink, horloge: () => DateTime.utc(2026, 12, 23));
    await Ecluse.redact('Bilan le 12 mars à 14h30.',
        etendu: _tout, journal: journal);
    expect(sink.entries.single.counts, {'date': 1, 'heure': 1});
    expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
  });
}
