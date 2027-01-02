import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-815 (décision 216) : la page écrit près de la zone de dépôt les bornes
/// que le serveur applique (500 000 caractères ; budget des nombres dictés) et
/// y montre le motif d'un refus, celui que le serveur renvoie, sans extrait du
/// texte. Lus dans `web/index.html`, sans navigateur ; le comportement réel est
/// rejoué dans la PR avec Chromium.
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

  /// `500000` écrit « 500 000 », comme le message du serveur.
  String milliers(int n) =>
      n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ' ');

  test('la zone de dépôt écrit la borne de taille du serveur', () {
    final zone = corps('<div class="dropzone" id="dropzone">', 1500);
    expect(zone, contains('id="depot-bornes"'));
    expect(zone, contains('${milliers(maxCaracteresTexte)} caractères'));
    expect(messageTexteTropLong, contains(milliers(maxCaracteresTexte)));
  });

  test('la zone de dépôt dit que trop de nombres dictés refuse le texte', () {
    final zone = corps('id="depot-bornes"', 700);
    expect(zone, contains('en toutes lettres'));
    expect(zone, contains('refusé en entier'));
    expect(zone, contains('rien n\'est envoyé'));
    // Le seuil du budget n'est pas écrit : il est en unités de travail, pas en
    // caractères, et la page ne doit pas en promettre un.
    expect(zone, isNot(contains('10 millions')));
    expect(TexteTropLourdException.message, contains('nombres dictés'));
  });

  test('un refus de dépôt ou de taille est montré dans la zone, en texte', () {
    expect(html, contains('id="depot-refus"'));
    expect(corps('id="depot-refus"', 120), contains('role="alert" hidden'));
    final f = corps('function afficheRefusDepot(message, cause)', 400);
    expect(f, contains("getElementById('depot-refus')"));
    expect(f, contains('.textContent = message'));
    expect(f, isNot(contains('innerHTML')));
    // Le motif est celui du serveur, jamais un texte écrit dans la page.
    final ingest = corps('async function ingestFile(file)', 1800);
    expect(ingest, contains('afficheRefusDepot(data.error)'));
  });

  test('un 413 du traitement ou de l\'aperçu est montré dans la zone', () {
    for (final debut in [
      'async function ouvrirApercu()',
      'async function envoyerApercu()',
    ]) {
      final f = corps(debut, 1800);
      expect(
          f, contains('if (res.status === 413) afficheRefusDepot(data.error)'),
          reason: debut);
    }
  });

  test('le motif est effacé à chaque nouvelle requête', () {
    expect(
        corps('function setBusy(busy)', 300), contains('effaceRefusDepot()'));
  });
}
