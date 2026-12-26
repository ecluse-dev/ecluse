import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1239 (fiche 3 de `agent/specs/P2-1219.md`) : numéros de procédure d'un
/// écrit d'avocat derrière leur libellé. Valeurs tirées avec une graine, toutes
/// inventées. Chemin mesuré : `Ecluse.redact`, sans option.
final Random _alea = Random(1239);

String _chiffres(int n) =>
    [for (var i = 0; i < n; i++) _alea.nextInt(10)].join();

String _lettres(int n) => [
      for (var i = 0; i < n; i++) 'ABCDEFGHJKLMNPQRSTUVWXYZ'[_alea.nextInt(24)]
    ].join();

/// Vingt valeurs par libellé : (phrase avec `%`, valeur).
final Map<String, List<(String, String Function())>> _formes = {
  'RG': [
    ('RG %', () => '24/${_chiffres(4)}'),
    ('R.G. : %', () => '23/${_chiffres(5)}'),
    ('N° RG %', () => 'F 22/${_chiffres(5)}'),
    ('Affaire enrôlée sous le numéro RG n° %.', () => '25/${_chiffres(3)}'),
  ],
  'Portalis': [
    ('Portalis %', () => '${_lettres(3)}0-W-B7H-G${_chiffres(1)}QZ'),
    ('N° Portalis : %', () => '${_lettres(4)}-V-B7G-${_lettres(3)}7'),
  ],
  'toque': [
    ('Toque %', () => 'S${_chiffres(4)}'),
    ('Avocat au barreau, toque : %', () => _chiffres(4)),
    ('TOQUE N° %', () => 'B ${_chiffres(3)}'),
  ],
  'police': [
    ('police n° %', () => 'BG ${_chiffres(4)} ${_chiffres(3)}'),
    ('Police d’assurance n° %', () => _chiffres(8)),
    ('Numéro de police : %', () => 'MR ${_chiffres(6)}'),
    ('police %', () => 'AX${_chiffres(7)}'),
  ],
  'dossier': [
    ('Dossier %', () => 'D${_chiffres(5)}'),
    ('Dossier n° %', () => '24/${_chiffres(3)}'),
    ('N/Réf. : %', () => '${_lettres(2)}-${_chiffres(5)}'),
    ('V/Réf : %', () => '24-${_chiffres(4)}'),
    ('Référence de dossier : %', () => '${_lettres(1)} ${_chiffres(6)}'),
  ],
};

void main() {
  test('0 numéro en clair sur 100 valeurs', () async {
    final enClair = <String>[];
    var total = 0;
    for (final MapEntry(key: libelle, value: formes) in _formes.entries) {
      for (var i = 0; i < 20; i++) {
        final (phrase, tire) = formes[i % formes.length];
        final valeur = tire();
        final texte = phrase.replaceFirst('%', valeur);
        final envoye = (await Ecluse.redact(texte)).maskedText;
        total++;
        // Ni lettre ni chiffre de la valeur ne doit rester.
        final attendu =
            phrase.replaceFirst('%', '').replaceAll(RegExp(r'\s+'), ' ');
        final reste = envoye
            .replaceAll(RegExp(r'\[[A-ZÉ_]+_[0-9]+\]'), '')
            .replaceAll(RegExp(r'\s+'), ' ');
        if (reste != attendu) enClair.add('$libelle : $texte -> $envoye');
      }
    }
    expect(total, 100);
    expect(enClair, isEmpty, reason: '${enClair.length} / $total');
  });

  test('témoins : textes inchangés', () async {
    for (final texte in [
      'Au titre de l’article 700 du CPC, 2 500 €.',
      'Audience du 12/03/2026 à 9 h 30.',
      'La police municipale est passée à 15 h.',
      'Appeler la police au 17.',
      'Une toque 100 % coton par cuisinier.',
      'Prévoir 3 toques et 12 charlottes.',
      'Dossier de 12 pages à relire.',
      'Dossier APA 2026 en cours.',
      'Le dossier ISO 9001 est à jour.',
      'Dossier du 12/03/2026.',
      'RG : à renseigner.',
      'Portalis est une plateforme.',
      'Police de caractères Arial 12.',
      'Provision : 1 200,00 € sur 24 mois.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });

  test('un montant derrière le numéro de police reste lisible', () async {
    final envoye =
        (await Ecluse.redact('police n° 12345678, prime 850 €')).maskedText;
    expect(envoye, endsWith(', prime 850 €'));
    expect(envoye, isNot(contains('12345678')));
  });
}
