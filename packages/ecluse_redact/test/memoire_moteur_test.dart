/// P2-1129 (spec P2-1110) : les détecteurs du moteur ne relisent pas deux fois
/// le même texte dans un appel. La clé est l'instance du détecteur, les
/// drapeaux et le texte ; rien ne survit à l'appel. Textes inventés.
library;

import 'dart:async';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/drapeaux.dart';
import 'package:test/test.dart';

/// La seconde colonne et le mot grammatical appris obligent à relire.
const _textes = [
  'Mme Sans est arrivée.\nBESOIN DE SANS POUR LA NUIT. Tél. 06 39 98 12 34, '
      'contact : claire@exemple.fr',
  'Patient;Agent;Téléphone\nPaul Quorvaux;Claire Malvaux;06 39 98 12 34\n'
      'Dr Anne DE LA ROCHE, 12 rue des Lilas 25000 Besançon.',
];

List<Object> _image(RedactResult r) => [
      r.maskedText,
      for (final e in r.entities) [e.type, e.start, e.end, e.confidence],
    ];

Future<String> _lis(Object detecteur, void Function() lecture) =>
    memoireDuMoteur<String>(detecteur, 't', () async {
      lecture();
      return 'r';
    }, empreinte: (r) => r);

void main() {
  test('une instance, un réglage, un texte : une seule lecture', () async {
    final un = Object();
    final autre = Object();
    final cle = Object();
    var lectures = 0;
    void lire() {
      drapeau(cle);
      lectures++;
    }

    await avecMemoire(() async {
      await _lis(un, lire);
      await _lis(un, lire);
      expect(lectures, 1);
      await _lis(autre, lire);
      expect(lectures, 2, reason: 'une autre instance relit');
      await runZoned(() => _lis(un, lire), zoneValues: {cle: true});
      expect(lectures, 3, reason: 'un drapeau lu a changé');
      Interrupteurs.regleParticule = false;
      try {
        await _lis(un, lire);
      } finally {
        Interrupteurs.regleParticule = true;
      }
      expect(lectures, 4, reason: 'un interrupteur a changé');
    });
    await _lis(un, lire);
    await _lis(un, lire);
    expect(lectures, 6, reason: 'hors d\'un appel, rien n\'est gardé');
  });

  test('les relectures d\'un appel reprennent les détecteurs du moteur',
      () async {
    for (final texte in _textes) {
      final normale = await Ecluse.redact(texte);
      late Memoire memoire;
      final verifiee = await observeMemoire(
          () => memoire = Memoire(verifie: true), () => Ecluse.redact(texte));
      expect(_image(verifiee), _image(normale));
      expect(memoire.reprisesDuMoteur, greaterThan(0));
      expect(memoire.divergences, 0);
      expect(memoire.entrees, 0, reason: 'vidée à la fin de l\'appel');
    }
  });

  test('rien ne passe d\'un appel à l\'autre', () async {
    final memoires = <Memoire>[];
    await observeMemoire(() {
      final m = Memoire();
      expect(m.entrees, 0);
      memoires.add(m);
      return m;
    }, () async {
      await Ecluse.redact(_textes[0]);
      await Ecluse.redact(_textes[0]);
    });
    expect(memoires, hasLength(2));
    expect(memoires.map((m) => m.entrees), everyElement(0));
    expect(memoires[1].reprisesDuMoteur, memoires[0].reprisesDuMoteur,
        reason: 'le second appel relit tout ce que le premier a lu');
  });

  test('les détecteurs de l\'application ne sont pas mémorisés', () async {
    late Memoire memoire;
    await observeMemoire(() => memoire = Memoire(),
        () => Ecluse.redact(_textes[0], detectors: Ecluse.defaultDetectors));
    expect(memoire.reprisesDuMoteur, 0);
  });
}
