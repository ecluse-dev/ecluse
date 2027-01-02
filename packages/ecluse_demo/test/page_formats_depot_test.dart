import 'dart:io';

import 'package:test/test.dart';

/// P2-781 (spec P2-777, T2) : la phrase de dépôt, l'attribut `accept` et la
/// mention des formats en option viennent de `/api/etat`. Lus dans
/// `web/index.html`, sans navigateur ; le comportement réel est rejoué dans la
/// PR avec Chromium, avec et sans formats en option.
void main() {
  // Sans la liste des personnes du service (P2-1852), placée entre les boutons
  // et la phrase des formats : les fenêtres ci-dessous visent le dépôt.
  final html = File('web/index.html').readAsStringSync().replaceFirst(
      RegExp(r'<details class="personnes".*?</details>', dotAll: true), '');

  String corps(String debut, [int n = 1500]) {
    final i = html.indexOf(debut);
    expect(i, greaterThanOrEqualTo(0), reason: debut);
    return html.substring(i, (i + n).clamp(0, html.length));
  }

  test('sans réponse de /api/etat, le HTML ne cite que txt, md et pdf', () {
    final zone = corps('<div class="dropzone" id="dropzone">', 900);
    expect(zone, contains('(.txt, .md, .pdf)'));
    expect(zone, contains('accept=".txt,.md,.pdf"'));
    for (final e in ['docx', 'odt', 'xlsx', 'ods']) {
      expect(zone, isNot(contains(e)), reason: 'en option, pas par défaut');
    }
    expect(zone, contains('id="depot-option"'));
    expect(zone, contains('id="depot-option" class="depot-option" hidden'));
  });

  test('la page tire accept et la phrase des listes du serveur', () {
    final f = corps('function afficheFormatsDepot(etat)', 1600);
    expect(f, contains('etat.formats'));
    expect(f, contains("getElementById('file-input').accept"));
    expect(f, contains("getElementById('depot-phrase').textContent"));
    expect(f, contains('etat.formatsEnOption'));
    expect(f, contains('cette démo'));
    expect(corps('async function chargerEtat()', 600),
        contains('afficheFormatsDepot(etat)'));
  });

  test('le texte est posé en textContent, jamais en HTML', () {
    final f = corps('function afficheFormatsDepot(etat)', 1600);
    final fin = f.indexOf('async function chargerEtat()');
    expect(fin, greaterThan(0));
    expect(f.substring(0, fin), isNot(contains('innerHTML')));
  });
}
