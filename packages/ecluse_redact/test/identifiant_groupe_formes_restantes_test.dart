import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1771 : les écritures d'un numéro groupé par trois restées en clair après
/// P2-1755 (sonde de #2433). Valeurs inventées, graine 1771.
void main() {
  final formes = <String, String Function(String a, String b, String c)>{
    'IPP n°': (a, b, c) => 'Mme Morvaux, IPP n° $a $b $c.',
    'IPP tiret': (a, b, c) => 'IPP - $a $b $c',
    'IPP à la ligne': (a, b, c) => 'IPP\n$a $b $c\nVu ce matin.',
    'deux espaces': (a, b, c) => 'IPP : $a  $b  $c',
    'tabulations': (a, b, c) => 'IPP : $a\t$b\t$c',
    'colonne IPP': (a, b, c) => 'Nom;IPP\nMorvaux;$a $b $c',
    'Matricule n°': (a, b, c) => 'Matricule n° $a $b $c.',
    'N º salarié': (a, b, c) => 'N º salarié $a $b $c',
  };

  for (final MapEntry(key: nom, value: forme) in formes.entries) {
    test('$nom : aucun groupe en clair', () async {
      final alea = Random(1771);
      String trois() => '${100 + alea.nextInt(900)}';
      var enClair = 0;
      for (var i = 0; i < 200; i++) {
        final groupes = [trois(), trois(), trois()];
        final texte = forme(groupes[0], groupes[1], groupes[2]);
        final r = await Ecluse.redact(texte);
        if (groupes.any((g) {
          final debut = texte.indexOf(g);
          return !r.entities.any((e) => e.start <= debut && debut + 3 <= e.end);
        })) {
          enClair++;
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
      expect(enClair, 0);
    });
  }

  test('un montant ou une période reste lisible', () async {
    for (final texte in [
      'IPP : 100 000 euros',
      'IPP : 150 000 €',
      'IPP 100 000 UI',
      'IEP 300 000 EUR',
      'Numéro d’allocataire : 150 000 000 €',
      'Numéro d’allocataire 500 000 euros',
      'Nous avons un no salarié 100 000 €',
      'IPP n° 100 000 euros',
      'IPP - 100 000 UI',
      'IPP\n100 000 euros',
      'n° salarié 2026-2027',
      'Numéro de salarié 2024/2025',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte, reason: texte);
    }
  });

  // Écart connu : un nombre de trois chiffres en tête de la ligne suivante
  // part avec le numéro (lecture aux lignes recollées, comme sous « IPP : »).
  test('les mots de la ligne suivante restent lisibles', () async {
    for (final (texte, reste) in [
      ('IPP\n806 337 608\n125 jours', 'jours'),
      ('IPP n° 806 337 608\n204 lits', 'lits'),
      ('IPP - 806 337 608\nVu ce matin.', '\nVu ce matin.'),
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('806')));
      expect(r.maskedText, endsWith(reste));
    }
  });

  test('sonde de #2467 : une unité après le numéro ne le démasque pas',
      () async {
    for (final texte in [
      'IPP : 806 337 608 UI',
      'IPP 806 337 608 UI de Mme Zorvelin',
      'IEP 806 337 608 UI',
      'IPP : 806 337 608 €',
      'IPP 806 337 608\t€ 45,00',
      'IPP : 806 337 608 euros',
      'IPP 806 337 608  euros',
      'N° d\'allocataire : 806 337 608 € 532',
      'Numéro de salarié : 806 337 608 € 1500',
      'Numéro de salarié : 482133 €',
      'Numéro de salarié : 48213 €',
      'Numéro de salarié 2026-2031',
      // Seconde sonde : « 000 » en fin de numéro ou en colonne voisine.
      'IPP 806 337 608\t000 €',
      'IPP 806 337 608  000 euros',
      'IPP : 806 337 608\t000 UI',
      'Numéro de salarié 806 337 608  000 €',
      'IPP : 806 337 000 €',
      'IPP 806 337 000 UI de Mme Zorvelin',
      'IPP : 806 337 000 Eur',
      'IEP 806 337 000 ui',
      'N° d\'allocataire : 806 337 000 €',
      'Numéro de salarié 482000 euros',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(
          r.entities.where((e) => e.type == EntityType.identifiant), isNotEmpty,
          reason: texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });
}
