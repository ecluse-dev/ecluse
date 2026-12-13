import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// Exclusions de paires pour l'option `prenomsInsee` (P2-415, décision 66,
/// mesure P2-413 : `agent/specs/P2-413.md` § 4).
///
/// Mesure P2-413, `Ecluse.detect` avec l'option sur la prose du dépôt : 10 faux
/// positifs sur 25 détections nouvelles, « Paris Cedex » (7) et « Patient
/// Stable » (3). « Paris » et « Patient » sont au fichier des prénoms de l'INSEE
/// et le mot qui suit passe pour un patronyme. On écarte la **paire** (P2-150),
/// jamais le prénom : un vrai « Paris Dupont » ou « Patient Morvan » reste
/// masqué (décision 59 : voisins écrits avant la correction). Effectifs
/// **inventés** ; l'option seule est touchée, la valeur par défaut ne change
/// pas (sans l'option, ces textes sont ce qu'ils étaient).
void main() {
  const tsv = '# Source : essai synthétique\n'
      'ALBANE\t900\n'
      'FRANCE\t4000\n'
      'LYON\t60\n'
      'PARIS\t3000\n'
      'PATIENT\t45\n'
      'SOULEYMANE\t800\n';

  late PrenomsInsee prenoms;

  setUpAll(() async {
    final octets = gzip.encode(utf8.encode(tsv));
    final f = FirstNameFrequencies((_) async => octets);
    await f.load();
    prenoms = PrenomsInsee(f, seuil: 20);
  });

  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte, prenomsInsee: prenoms)).maskedText;

  group('faux positifs de prose écartés avec l\'option', () {
    const intacts = {
      'Courrier envoyé à Paris Cedex 08 hier.': 'Paris Cedex',
      'Le courrier part pour Paris Cedex demain.': 'Paris Cedex',
      'Adresse : Lyon Cedex 03, service des archives.': 'Lyon Cedex',
      'Bilan du jour : Patient Stable depuis ce matin.': 'Patient Stable',
      'Le Patient Stable est rentré chez lui.': 'Patient Stable',
      'PARIS CEDEX est la forme en capitales.': 'PARIS CEDEX',
    };
    intacts.forEach((texte, paire) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, contains(paire), reason: m);
        expect(m, isNot(contains('[NOM_')), reason: m);
      });
    });
  });

  group('voisins : un vrai nom à côté de ces paires reste masqué', () {
    const voisins = {
      'Paris Cedex 08 : Souleymane Guimard a répondu.': ['Guimard'],
      'Patient Stable, suivi par Albane Querlin.': ['Querlin'],
      'Visite de Paris Dupont puis de France Dupuis.': ['Dupont', 'Dupuis'],
      'Patient Morvan sorti, Lyon Cedex 03 prévenu.': ['Morvan'],
      'Albane Querlin, Paris Cedex 08, patient stable.': ['Querlin'],
    };
    voisins.forEach((texte, noms) {
      test(texte, () async {
        final m = await masque(texte);
        for (final n in noms) {
          expect(m, isNot(contains(n)), reason: m);
        }
      });
    });
  });

  test('restauration exacte avec les paires écartées', () async {
    const texte = 'Paris Cedex 08 : Souleymane Guimard, Patient Stable.';
    final r = await Ecluse.redact(texte, prenomsInsee: prenoms);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('option désactivée : sortie identique à celle d\'avant P2-615',
      () async {
    const texte = 'Paris Cedex 08 : Patient Stable, Souleymane Guimard.';
    final sans =
        (await Ecluse.redact(texte, prenomsInsee: PrenomsInsee.desactive))
            .maskedText;
    expect(sans, contains('Paris Cedex'));
    expect(sans, contains('Patient Stable'));
    expect(sans, contains('Souleymane'));
  });

  test(
      'sans argument (défaut P2-615) : les paires restent en clair, le nom '
      'est masqué', () async {
    const texte = 'Paris Cedex 08 : Patient Stable, Souleymane Guimard.';
    final defaut = (await Ecluse.redact(texte)).maskedText;
    expect(defaut, contains('Paris Cedex'));
    expect(defaut, contains('Patient Stable'));
    expect(defaut, isNot(contains('Souleymane')));
    expect(defaut, isNot(contains('Guimard')));
  });
}
