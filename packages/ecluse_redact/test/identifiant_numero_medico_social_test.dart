import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1268 (fiche 1 de `agent/specs/P2-1259.md`) : numéros du médico-social
/// derrière leur libellé. Valeurs tirées avec la graine 1268, toutes
/// inventées. Les témoins ont été écrits avant la règle.
/// Chemin mesuré : `Ecluse.redact`, sans option.
final Random _alea = Random(1268);

String _chiffres(int n) =>
    [for (var i = 0; i < n; i++) _alea.nextInt(10)].join();

String _lettre() => 'ABCDEFGHJKLMNPRSTVWXYZ'[_alea.nextInt(22)];

/// (phrase avec `%`, valeur).
final Map<String, List<(String, String Function())>> _formes = {
  'allocataire CAF': [
    ('Allocataire CAF : %', () => '${_chiffres(7)} ${_lettre()}'),
    ('Allocataire CAF : %', () => _chiffres(7)),
    ('N° allocataire CAF %', () => '${_chiffres(7)}${_lettre()}'),
    ('Allocataire CAF % (Doubs).', () => '${_chiffres(7)} ${_lettre()}'),
  ],
  'numéro d’allocataire': [
    ('N° allocataire : %', () => '${_chiffres(7)} ${_lettre()}'),
    ('Numéro d’allocataire : %', () => '${_chiffres(7)}${_lettre()}'),
    ('N° d\'allocataire % depuis 2019.', () => '${_chiffres(7)} K'),
    ('n° allocataire %, à rappeler.', () => '${_chiffres(7)} ${_lettre()}'),
  ],
  'Réf. MDPH': [
    ('Réf. MDPH : %', () => _chiffres(6)),
    ('Ref MDPH %', () => _chiffres(6)),
    ('Référence MDPH : %', () => '2025-${_chiffres(5)}'),
    ('N° MDPH : %', () => _chiffres(6)),
    ('Dossier MDPH n° %', () => '${_lettre()}${_chiffres(5)}'),
  ],
  'projet personnalisé': [
    ('Avenant au projet personnalisé n° %', () => '2026-${_chiffres(3)}-D'),
    ('Projet personnalisé n° % signé.', () => '2025-${_chiffres(4)}'),
    (
      'PROJET PERSONNALISÉ N° %',
      () => '${_lettre()}${_lettre()}-${_chiffres(4)}'
    ),
    ('Projet d’accompagnement personnalisé n° %', () => _chiffres(5)),
  ],
};

const _temoins = [
  'Projet personnalisé n° 3 à revoir.',
  'Avenant au projet personnalisé n° 2, signé le 12/03/2026.',
  'Projet personnalisé 2026 : réunion le 4 mai.',
  'Projet personnalisé n° 2026 en préparation.',
  'Allocataire CAF : 450 € versés en mars.',
  'Allocataire CAF depuis le 12/03/2019.',
  'Allocataire CAF : 12 personnes dans le service.',
  'Le nombre d’allocataires CAF est de 125000 dans le département.',
  'N° allocataire : à demander.',
  'Réf. MDPH : voir notification.',
  'Réf. MDPH du 12/03/2026.',
  'Dossier MDPH 2026 en cours.',
  'Réf. MDPH : 2026',
  'MDPH : 3 dossiers en attente.',
  'La MDPH a reçu 1200 demandes en 2025.',
  'Numéro MDPH à 14h30 au standard.',
  'Projet d’accompagnement : budget n° 4.',
];

void main() {
  test('0 numéro en clair sur 100 valeurs par libellé', () async {
    for (final MapEntry(key: libelle, value: formes) in _formes.entries) {
      final enClair = <String>[];
      for (var i = 0; i < 100; i++) {
        final (phrase, tire) = formes[i % formes.length];
        final valeur = tire();
        final envoye =
            (await Ecluse.redact(phrase.replaceFirst('%', valeur))).maskedText;
        // Ni lettre ni chiffre de la valeur ne doit rester.
        final attendu =
            phrase.replaceFirst('%', '').replaceAll(RegExp(r'\s+'), ' ');
        final reste = envoye
            .replaceAll(RegExp(r'\[[A-ZÉ_]+_[0-9]+\]'), '')
            .replaceAll(RegExp(r'\s+'), ' ');
        if (reste != attendu) enClair.add('$valeur -> $envoye');
      }
      expect(enClair, isEmpty, reason: '$libelle : ${enClair.length} / 100');
    }
  });

  test('témoins : « n° 3 », montants et dates inchangés', () async {
    final changes = <String>[];
    for (final texte in _temoins) {
      final envoye = (await Ecluse.redact(texte)).maskedText;
      if (envoye != texte) changes.add('$texte -> $envoye');
    }
    expect(changes, isEmpty);
  });

  test('la préposition « A » derrière le numéro reste lisible', () async {
    final r = await Ecluse.redact('Allocataire CAF 8096244 A compter de mars.');
    expect(r.maskedText, endsWith(' A compter de mars.'));
  });
}
