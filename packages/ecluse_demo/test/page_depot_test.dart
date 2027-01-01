import 'dart:io';

import 'package:test/test.dart';

/// P2-774 (constats 2 à 4 de la revue P2-773) : lus dans `web/index.html`,
/// sans navigateur ; le comportement réel est rejoué dans la PR avec Chromium.
///
/// - un exemple ou un fichier déposé ferme l'aperçu ouvert (`.value = …`
///   n'émet pas d'événement `input`) ;
/// - un dépôt refusé le dit : le texte visible est celui d'avant ;
/// - un fichier lâché hors de la zone n'ouvre rien dans le navigateur.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String corps(String debut, [int n = 1500]) {
    final i = html.indexOf(debut);
    expect(i, greaterThanOrEqualTo(0), reason: debut);
    return html.substring(i, (i + n).clamp(0, html.length));
  }

  test('charger un exemple ferme l\'aperçu ouvert', () {
    expect(corps('function loadSample(index)'),
        contains('invalideApercuTexteRemplace()'));
    expect(corps('function invalideApercuTexteRemplace()', 200),
        contains('revientAuDebut('));
  });

  test('un fichier déposé ferme l\'aperçu ouvert, après avoir écrit le texte',
      () {
    final f = corps('async function ingestFile(file)');
    final ecrit = f.indexOf("getElementById('free-text').value = data.text");
    final ferme = f.indexOf('invalideApercuTexteRemplace()');
    expect(ecrit, greaterThanOrEqualTo(0));
    expect(ferme, greaterThan(ecrit));
  });

  test('un dépôt refusé dit que le texte affiché est celui d\'avant', () {
    final f = corps('async function ingestFile(file)', 2200);
    expect(f, contains('setStatus(data.error + texteInchange(), true)'));
    expect(
        f,
        contains(
            'impossible de contacter le serveur local.\' + texteInchange()'));
    expect(corps('function texteInchange()', 300),
        contains('Le texte affiché est celui d\\\'avant'));
  });

  test('un dépôt refusé n\'efface ni avertissements ni nom de fichier', () {
    final f = corps('async function ingestFile(file)');
    final avantRefus = f.substring(0, f.indexOf('if (data.error)'));
    expect(avantRefus, isNot(contains('afficheAvertissementsIngestion')));
    expect(avantRefus, isNot(contains('dropzone-filename')));
  });

  test('un fichier lâché hors de la zone est ignoré, le texte glissé non', () {
    final f = corps('function setupDropzone()', 3500);
    expect(f, contains("window.addEventListener('dragover'"));
    expect(f, contains("window.addEventListener('drop'"));
    expect(f, contains("includes('Files')"));
    expect(f, contains("dropEffect = 'none'"));
    // Le garde ne s'applique qu'aux fichiers : sans lui, déposer du texte dans
    // le champ serait annulé.
    expect(f, contains('if (!porteDesFichiers(e)) return;'));
  });
}
