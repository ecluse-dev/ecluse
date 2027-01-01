import 'dart:io';

import 'package:test/test.dart';

/// P2-1472 : l'aperçu comptait ensemble les passages du texte et ceux de la
/// consigne (« 9 éléments »), le compteur d'après l'envoi ne compte que le
/// texte (« 8 »). L'aperçu compte désormais le texte comme le compteur, et dit
/// la consigne à part. Lu dans `web/index.html`, sans navigateur ; le
/// comportement réel est rejoué dans la PR avec Chromium.
void main() {
  final html = File('web/index.html').readAsStringSync();

  test('le compte de l\'aperçu sépare le texte et la consigne', () {
    expect(
        html,
        contains(
            'resumeApercu(apercu.entites.concat(apercu.ajouts), apercu.entitesConsigne.concat(apercu.ajoutsConsigne))'));
    final debut = html.indexOf('function resumeApercu(duTexte, deLaConsigne)');
    expect(debut, greaterThanOrEqualTo(0));
    final f = html.substring(debut, debut + 600);
    // Le texte : la même phrase que le compteur d'après l'envoi.
    expect(f, contains('countsSentence(duTexte)'));
    expect(f, contains('Votre demande, comptée à part : '));
  });

  test('après l\'envoi, le compteur ne compte que les entités du texte', () {
    expect(html, contains('countsSentence(data.entities)'));
  });
}
