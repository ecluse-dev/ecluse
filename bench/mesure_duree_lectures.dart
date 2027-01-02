// P2-998 : durée de `Ecluse.redact` par profil de texte et par taille.
// Données entièrement synthétiques, graine fixe. Lancé par
// `bench/mesure_duree_lectures.sh`, qui compile ce fichier dans deux versions.
//
// Usage : mesure <profil> <pages> <sans|avec> [passages]
// Sortie : profil;pages;dossier;caractères;médiane_ms;entités
import 'dart:io';
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';

const _caracteresParPage = 3000;

const _prenoms = ['Paul', 'Claire', 'Marc', 'Julie', 'Hugo', 'Nadia', 'Louis'];
const _noms = [
  'Quorvaux', 'Malvaux', 'Terrignon', 'Vaubrelle', 'Kessandre', 'Ombreval', //
  'Pradelune', 'Sarmentier',
];
const _mots = [
  'le', 'dossier', 'est', 'transmis', 'à', 'la', 'réunion', 'du', 'service', //
  'pour', 'une', 'relecture', 'des', 'consignes', 'avant', 'la', 'fin', 'de',
  'semaine', 'sans', 'changement', 'prévu',
];

String genere(String profil, int pages) {
  final r = Random(42);
  T un<T>(List<T> l) => l[r.nextInt(l.length)];
  String phrase() {
    final m = [for (var i = 0; i < 8 + r.nextInt(8); i++) un(_mots)];
    return '${m.join(' ')}.';
  }

  String nom() => '${un(_noms)}';
  final b = StringBuffer();
  if (profil == 'tableau') b.writeln('Patient;Agent;Téléphone;Commune;Note');
  var n = 0;
  while (b.length < pages * _caracteresParPage) {
    n++;
    switch (profil) {
      case 'ordinaire':
        b.write('${phrase()} ${phrase()} ${phrase()} ');
        if (n % 5 == 0) {
          b.writeln('Mme ${un(_prenoms)} ${nom()} a été reçue au foyer.');
        }
      case 'liste':
        b.writeln(
          '- ${un(_prenoms)} ${nom().toUpperCase()}, né le '
          '${1 + r.nextInt(28)}/0${1 + r.nextInt(9)}/19${50 + r.nextInt(49)}, '
          '06 39 98 ${10 + r.nextInt(89)} ${10 + r.nextInt(89)}, '
          '${1 + r.nextInt(90)} rue des Lilas, 70000 Vesoul',
        );
      case 'tableau':
        b.writeln(
          '${un(_prenoms)} ${nom()};${nom()} ${un(_prenoms)};'
          '06 39 98 ${10 + r.nextInt(89)} ${10 + r.nextInt(89)};Vesoul;'
          '${un(_mots)} ${un(_mots)}',
        );
      case 'capitales':
        b.write('${phrase().toUpperCase()} ');
        if (n % 3 == 0) {
          b.writeln(
            'M. ${un(_prenoms).toUpperCase()} ${nom().toUpperCase()} '
            'RÉSIDENCE LES TILLEULS À VESOUL.',
          );
        }
      case 'titres':
        b.writeln(
          'Le Prof. ${nom()} et Mme ${nom()} voient M. ${nom()}, '
          'Dr ${nom()} et Mme la directrice ${nom()} à l’EHPAD Les Tilleuls.',
        );
      default:
        throw ArgumentError('profil inconnu');
    }
  }
  return b.toString();
}

Future<void> main(List<String> args) async {
  final profil = args[0];
  final pages = int.parse(args[1]);
  final avecDossier = args[2] == 'avec';
  final passages = args.length > 3 ? int.parse(args[3]) : 5;
  final texte = genere(profil, pages);

  // Un passage de chauffe sur une page, non compté.
  await Ecluse.redact(genere(profil, 1));
  final durees = <int>[];
  var entites = 0;
  for (var i = 0; i < passages; i++) {
    final dossier = avecDossier ? Dossier() : null;
    final s = Stopwatch()..start();
    final res = await Ecluse.redact(texte, dossier: dossier);
    s.stop();
    durees.add(s.elapsedMicroseconds);
    entites = res.entities.length;
    dossier?.fermer();
  }
  durees.sort();
  stdout.writeln(
    '$profil;$pages;${args[2]};${texte.length};'
    '${(durees[durees.length ~/ 2] / 1000).toStringAsFixed(1)};$entites',
  );
}
