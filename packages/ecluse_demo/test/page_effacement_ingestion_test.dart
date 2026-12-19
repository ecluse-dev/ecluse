import 'dart:io';

import 'package:test/test.dart';

/// P2-747 : l'avertissement d'ingestion et la ligne « Fichier chargé » ne
/// survivent pas à un changement du texte, et le sélecteur de fichier propose
/// tous les formats que l'API lit. Lus dans `web/index.html` et le README,
/// sans navigateur (écarts E1 à E3 de la mesure P2-745).
///
/// Pourquoi : un avertissement « l'en-tête n'est pas lu » collé à un autre
/// texte (tapé, ou un exemple) dit une chose fausse du texte affiché, et le
/// client peut y voir un défaut ; l'ancien nom de fichier fait croire que le
/// texte vient de ce fichier.
void main() {
  final html = File('web/index.html').readAsStringSync();
  final readme = File('README.md').readAsStringSync();

  String corps(String debut) {
    final i = html.indexOf(debut);
    expect(i, greaterThanOrEqualTo(0), reason: debut);
    // Corps de la fonction ou du gestionnaire : jusqu'à la ligne de
    // fermeture qui suit, assez large pour quelques lignes.
    return html.substring(i, (i + 700).clamp(0, html.length));
  }

  // P2-781 : Word et LibreOffice sont en option ; le HTML ne cite que le
  // défaut, et la page y ajoute ce que /api/etat annonce (voir
  // page_formats_depot_test.dart).
  test(
      'le sélecteur de fichier propose .pdf, les formats en option viennent '
      'du serveur', () {
    final m = RegExp(r'<input[^>]*id="file-input"[^>]*>').firstMatch(html)!;
    final accept = RegExp(r'accept="([^"]*)"').firstMatch(m.group(0)!)!;
    expect(accept.group(1)!.split(','), ['.txt', '.md', '.pdf']);
    expect(html, contains('(.txt, .md, .pdf)'));
  });

  test('une fonction efface la liste d\'avertissements et « Fichier chargé »',
      () {
    expect(html, contains('function effaceIngestion()'));
    final f = corps('function effaceIngestion()');
    expect(f, contains('afficheAvertissementsIngestion([])'));
    expect(f, contains("getElementById('dropzone-filename').textContent = ''"));
  });

  test('charger un exemple efface l\'ingestion', () {
    expect(corps('function loadSample(index)'), contains('effaceIngestion()'));
  });

  test(
      'modifier le texte à la main n\'efface l\'ingestion que si le champ est vide',
      () {
    // Décision 195 : l'avertissement reste jusqu'à l'effacement complet.
    final f = corps("getElementById('free-text').addEventListener('input'");
    expect(
        f,
        contains(
            "if (!document.getElementById('free-text').value) effaceIngestion()"));
  });

  test('charger un fichier n\'est pas effacé par sa propre écriture du texte',
      () {
    // ingestFile renseigne `value` : aucun événement `input` n'est émis, mais
    // l'ordre compte : l'avertissement du nouveau fichier est posé après.
    final f = corps('async function ingestFile(file)');
    // P2-774 : l'ancienne ingestion n'est effacée qu'au remplacement du texte.
    expect(
        html.indexOf(
            'effaceIngestion();\n      document.getElementById(\'free-text\').value = data.text'),
        greaterThan(html.indexOf('async function ingestFile(file)')));
    expect(f, isNotEmpty);
    final i =
        html.indexOf('afficheAvertissementsIngestion(data.avertissements)');
    final ecrit = html.indexOf(r'`Fichier chargé : ${file.name}`');
    expect(ecrit, greaterThanOrEqualTo(0));
    expect(i, greaterThan(ecrit));
  });

  test('le README ne promet plus « 0 jeton non restauré »', () {
    expect(readme, isNot(contains('0 jeton non restauré')));
    final ligne = readme
        .split('\n')
        .firstWhere((l) => l.startsWith('| 2:30 (jeton non restauré)'));
    expect(ligne, contains('aucune ligne'));
  });
}
