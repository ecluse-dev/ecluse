// P2-1834 : références de justice et de qualité des courriers rédigés
// (mesure P2-1816). Numéros tirés au hasard (graine 1834), jamais d'un
// document réel.
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

final _hasard = Random(1834);

String _chiffres(int n) =>
    [for (var i = 0; i < n; i++) _hasard.nextInt(10)].join();

String _annee() => '20${20 + _hasard.nextInt(8)}';

String _lettre() => 'ABCDEFGHJKLMNPRSTVWXYZ'[_hasard.nextInt(22)];

/// Libellés d'une référence, et le tirage de sa valeur.
final Map<String, (List<String>, String Function())> _formes = {
  'répertoire civil': (
    [
      'répertoire civil n° ',
      'Répertoire civil n°',
      'répertoire civil : ',
      'RÉPERTOIRE CIVIL N° ',
      'répertoire civil numéro ',
    ],
    () => switch (_hasard.nextInt(3)) {
          0 => 'RC ${_chiffres(2)}/${_chiffres(4)}',
          1 => '${_chiffres(2)}/${_chiffres(5)}',
          _ => 'RC\u00A0${_chiffres(2)}/${_chiffres(4)}',
        },
  ),
  'numéro de minute': (
    [
      'numéro de minute ',
      'Numéro de minute : ',
      'n° de minute ',
      'minute n° ',
      'numéro\u00A0de\u00A0minute\u00A0',
    ],
    () => '${_annee()}/${_chiffres(4)}',
  ),
  'référence du dossier': (
    [
      'Référence du dossier : ',
      'référence du dossier ',
      'référence de dossier n° ',
      'Référence du dossier\u00A0: ',
      'réf. du dossier : ',
    ],
    () => switch (_hasard.nextInt(3)) {
          0 => '${_lettre()} ${_chiffres(2)}/${_chiffres(4)}',
          1 => '${_lettre()}${_chiffres(2)}/${_chiffres(4)}',
          _ => '${_lettre()}-${_annee()}-${_chiffres(3)}',
        },
  ),
  'contrat de séjour': (
    [
      'contrat de séjour n° ',
      'Contrat de séjour n°',
      'contrat de séjour numéro ',
      'n° de contrat de séjour : ',
      'contrat de séjour N° ',
    ],
    () => switch (_hasard.nextInt(3)) {
          0 => 'CS-${_annee()}-${_chiffres(4)}',
          1 => 'CS ${_annee()} ${_chiffres(4)}',
          _ => 'CS-${_chiffres(4)}-B',
        },
  ),
  'évènement indésirable': (
    [
      'déclaration d’évènement indésirable n° ',
      "déclaration d'événement indésirable n° ",
      'évènement indésirable n°',
      'Évènement indésirable grave n° ',
      'évènement indésirable numéro ',
    ],
    () => 'EI-${_annee()}-${_chiffres(4)}',
  ),
};

void main() {
  for (final forme in _formes.entries) {
    test('${forme.key} : 0 référence en clair sur 50', () async {
      final (libelles, tirer) = forme.value;
      for (var i = 0; i < 50; i++) {
        final valeur = tirer();
        final texte = 'Objet : ${libelles[i % libelles.length]}$valeur.';
        final resultat = await Ecluse.redact(texte);
        for (final morceau in RegExp('[A-Z0-9]{2,}').allMatches(valeur)) {
          expect(resultat.maskedText, isNot(contains(morceau[0]!)),
              reason: 'forme ${i % libelles.length}, tirage $i');
        }
        expect(Ecluse.restore(resultat.maskedText, resultat.mapping), texte);
      }
    });
  }

  test('préfixe long, minuscules, « est », suffixe collé', () async {
    for (final (texte, attendu) in [
      ('répertoire civil n° rc 22/0193', 'répertoire civil n° [IDENTIFIANT_1]'),
      (
        'Le numéro de minute est 2022/3381.',
        'Le numéro de minute est [IDENTIFIANT_1].'
      ),
      (
        'référence du dossier DOSS-2024-001',
        'référence du dossier [IDENTIFIANT_1]'
      ),
      ('contrat de séjour n° 4512bis', 'contrat de séjour n° [IDENTIFIANT_1]'),
      ('numéro de minute 2022/12', 'numéro de minute [IDENTIFIANT_1]'),
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, attendu, reason: texte);
    }
  });

  test('suffixe collé : aucun chiffre en clair (sonde de #2521)', () async {
    for (final valeur in [
      '2026-0457a', '2026-0457bis', 'A-45812bis', '24510ter', '22/0193bis',
      '45812e', '2451a', 'CS-0931-B', //
    ]) {
      for (final libelle in [
        'numéro de minute : ',
        'référence du dossier : ',
        'contrat de séjour n° ',
      ]) {
        final r = await Ecluse.redact('$libelle$valeur, à classer.');
        expect(r.maskedText, '$libelle[IDENTIFIANT_1], à classer.',
            reason: '$libelle$valeur');
      }
    }
    expect((await Ecluse.redact('contrat de séjour CS-0931-B')).maskedText,
        'contrat de séjour [IDENTIFIANT_1]');
  });

  test('pages, lois, décrets, dates et rangs restent lisibles', () async {
    for (final texte in [
      'Voir page 24/77 du contrat de séjour.',
      'La loi n° 2002-2 et le décret n° 2004-1274 s’appliquent.',
      'Le répertoire civil 2026 est tenu au greffe.',
      'Évènement indésirable n° 3 de la série.',
      'contrat de séjour n° 2 signé hier',
      'Référence du dossier : 2026',
      'numéro de minute 12/03/2026',
      'Une minute 30 de silence.',
      'La référence du dossier est la loi 2002.',
      'contrat de séjour de 24 mois',
      'référence du dossier page 245',
      'contrat de séjour numéro du 12/03/2026',
      'CONTRAT DE SÉJOUR DU 12/03/2026',
      'Contrat de séjour : 1250 € par mois.',
      'Évènement indésirable : 125 signalements en 2026.',
      'Évènement indésirable grave : 112 appelés.',
      'Contrat de séjour 100% signé.',
      'Événement indésirable : 250 mg administrés au lieu de 25.',
      'Contrat de séjour : 180 jours.',
      'Évènement indésirable : SAMU 115.',
      'Évènement indésirable grave : ARS 2026-2028.',
      'RÉFÉRENCE DU DOSSIER DU 12/03/2026',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte, reason: texte);
    }
  });
}
