// Mesure P2-615 : coût de la table des prénoms compilée dans le code.
//
//   dart run bin/mesure_prenoms_integres.dart
//
// Un processus = une mesure (le coût d'import et de première lecture n'existe
// qu'une fois par processus) : relancer plusieurs fois pour une médiane.
// Imprime : mémoire résidente avant et après la première lecture, durée de la
// première lecture (parsing des ~25 000 lignes), durée d'un appel suivant, et,
// pour comparaison, le chargement de l'asset (disque + gunzip) par
// `FirstNameFrequencies.load`. Aucune donnée réelle : un prénom du fichier
// public et des textes synthétiques.
//
// Chemin mesuré : `FirstNameFrequencies.integre()` puis `Ecluse.redact`
// (le chemin que reçoit le LLM), jamais le moteur seul.
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

int mo(int octets) => (octets / (1024 * 1024)).round();

Future<void> main() async {
  final rss0 = ProcessInfo.currentRss;
  final t0 = Stopwatch()..start();
  final integre = FirstNameFrequencies.integre();
  final effectif = integre.effectif('souleymane'); // première lecture
  t0.stop();
  final rss1 = ProcessInfo.currentRss;
  final t1 = Stopwatch()..start();
  for (var i = 0; i < 1000; i++) {
    integre.effectif('souleymane');
  }
  t1.stop();

  final t2 = Stopwatch()..start();
  final r = await Ecluse.redact('Contacter Souleymane Aubry demain.');
  t2.stop();
  final t3 = Stopwatch()..start();
  for (var i = 0; i < 200; i++) {
    await Ecluse.redact('Contacter Souleymane Aubry demain.');
  }
  t3.stop();
  final t4 = Stopwatch()..start();
  for (var i = 0; i < 200; i++) {
    await Ecluse.redact('Contacter Souleymane Aubry demain.',
        prenomsInsee: PrenomsInsee.desactive);
  }
  t4.stop();

  final t5 = Stopwatch()..start();
  final asset =
      FirstNameFrequencies(fileAssets(assetsDir: '../ecluse_reference/assets'));
  await asset.load();
  t5.stop();
  final rss2 = ProcessInfo.currentRss;

  stdout
    ..writeln('effectif lu : $effectif ; texte masqué : ${r.maskedText}')
    ..writeln('RSS avant : ${mo(rss0)} Mo ; après 1re lecture de la table '
        'intégrée : ${mo(rss1)} Mo (+${mo(rss1 - rss0)} Mo)')
    ..writeln('1re lecture (parsing) : ${t0.elapsedMicroseconds / 1000} ms ; '
        '1 consultation ensuite : ${t1.elapsedMicroseconds / 1000} µs')
    ..writeln('1er Ecluse.redact par défaut (table déjà lue) : '
        '${t2.elapsedMicroseconds / 1000} ms')
    ..writeln('200 Ecluse.redact par défaut : '
        '${(t3.elapsedMicroseconds / 200).round()} µs chacun ; '
        'option désactivée : ${(t4.elapsedMicroseconds / 200).round()} µs')
    ..writeln('Pour comparaison, chargement de l\'asset (disque + gunzip + '
        'parsing) : ${t5.elapsedMicroseconds / 1000} ms ; RSS ensuite '
        '${mo(rss2)} Mo');
}
