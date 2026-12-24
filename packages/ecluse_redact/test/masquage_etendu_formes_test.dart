/// P2-1036 (retour de sonde sur #1572) : formes collées, séparateurs de date
/// insécables ou longs, listes de nombres, durées. Tout est inventé.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<List<String>> _valeurs(String texte, FamilleEtendue famille) async {
  final r = await Ecluse.redact(texte, etendu: {famille});
  expect(Ecluse.restore(r.maskedText, r.mapping), texte,
      reason: 'restauration inexacte');
  final type =
      famille == FamilleEtendue.dates ? EntityType.date : EntityType.heure;
  return [for (final e in r.entities.where((e) => e.type == type)) e.value];
}

void main() {
  group('heures collées à une étiquette ou à une date', () {
    for (final (texte, valeur) in const [
      ('Heure:14:30', '14:30'),
      ('Heure :14:30', '14:30'),
      ('Arrivée:14h.', '14h'),
      ('Reçu 12/03/2026,14h30 au guichet.', '14h30'),
      ('Reçu 12/03,14:30 au guichet.', '14:30'),
      ('Passage à 3:15 noté.', '3:15'),
      ('Salle réservée à 14H.', '14H'),
    ]) {
      test(texte, () async {
        expect(await _valeurs(texte, FamilleEtendue.heures), contains(valeur));
      });
    }
  });

  group('dates à séparateurs insécables, tirets longs, ou collées', () {
    for (final (texte, valeur) in const [
      ('Reçu 12/03/2026,14h30 au guichet.', '12/03/2026'),
      ('Passage 14h30,12/03/2026 noté.', '12/03/2026'),
      ('Arrivée 12\u00A003\u00A02026 à la gare.', '12\u00A003\u00A02026'),
      ('Arrivée 12\u202F03\u202F2026 à la gare.', '12\u202F03\u202F2026'),
      ('Arrivée 12\u201103\u20112026.', '12\u201103\u20112026'),
      ('Arrivée 12\u201303\u20132026.', '12\u201303\u20132026'),
      ('Export du 2026\u201103\u201112 terminé.', '2026\u201103\u201112'),
      ('Absent du 3\u20137 février.', '3\u20137 février'),
    ]) {
      test(texte, () async {
        expect(await _valeurs(texte, FamilleEtendue.dates), contains(valeur));
      });
    }
  });

  test('une liste de jours suivie d\'un mois reste masquée en entier',
      () async {
    final liste = [for (var j = 1; j <= 31; j++) '$j'].join(', ');
    expect(await _valeurs('Présent les $liste mars.', FamilleEtendue.dates),
        contains('$liste mars'));
  });

  test('16 000 petits nombres : le temps croît comme la taille', () async {
    final texte = [for (var i = 1; i <= 16000; i++) '${i % 9 + 1}'].join(', ');
    final chrono = Stopwatch()..start();
    await Ecluse.redact(texte, etendu: {FamilleEtendue.dates});
    // 35 s avant la correction, 2 s après, sur la machine de la mesure.
    expect(chrono.elapsed, lessThan(const Duration(seconds: 15)));
  });

  group('durées laissées', () {
    for (final texte in const [
      'La batterie tient 10 h.',
      'Durée de l\'entretien : 00:45:00.',
      'Les heures supplémentaires atteignent 22 h ce trimestre.',
      'Le cycle prévoit des journées de 12h.',
      'Formation comptée 6h dans le temps de travail.',
      'Compter 2 à 3 h de récupération après l\'examen.',
      'Le salarié a travaillé 9h sans pause suffisante.',
      'Unité composée de 14 H et 16 F.',
      'Pause après 6 heures de travail.',
      'Solde d\'heures supplémentaires : 12h45.',
      'Temps de trajet moyen : 0:35 par tournée.',
      'Maquette au 1:50 exposée.',
      'Salle 14H, au fond du couloir.',
    ]) {
      test(texte, () async {
        expect(await _valeurs(texte, FamilleEtendue.heures), isEmpty);
      });
    }
  });
}
