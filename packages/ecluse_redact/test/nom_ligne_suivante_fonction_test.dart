import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1294 : « Me Martin⏎Avocat », « c/ Martin⏎Réf. ». « Martin » est aussi un
/// prénom, et P2-1261 lisait le mot de la ligne suivante comme son patronyme.
void main() {
  const lisibles = {
    'Cabinet de Me Martin\nAvocat au barreau de Besançon': 'Avocat',
    'Cabinet de Me Martin\nAvocate au Barreau de Lyon': 'Avocate',
    'Me Martin\nAvocat à la Cour': 'Avocat',
    'ME MARTIN\nAVOCAT AU BARREAU': 'AVOCAT',
    'Julie Martin\nAvocat au barreau de Dole': 'Avocat',
    'Me Martin\nAvocat': 'Avocat',
    'Me Martin\r\nAvocate\r\n': 'Avocate',
    'Maître Bernard\nAvocat associé': 'Avocat',
    'Me Jean Martin\nAvocat.': 'Avocat',
    'Me\u00A0Martin\nAvocat, 3 rue des Lilas': 'Avocat',
    'Me Martin\nNotaire': 'Notaire',
    'Maître Robert\nHuissier': 'Huissier',
    'Me Thomas\nJuriste': 'Juriste',
    'Affaire c/ Martin\nRéf. : 24-118': 'Réf',
    'Affaire C/ Martin\nRéf.': 'Réf',
    'Me Martin\nRef dossier : 12': 'Ref',
    'Vu Martin\nRéf n° 12': 'Réf',
    'Affaire c/ Mme Martin\nRéf': 'Réf',
  };
  for (final MapEntry(key: texte, value: mot) in lisibles.entries) {
    test('lisible : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains(mot), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Sans marqueur de personne du droit, ou avec une suite de phrase, le mot
  // reste lu comme un patronyme : le doute profite au masquage.
  const masques = {
    'Vu Josiane\nAvocat au petit déjeuner': 'Avocat',
    'Vu Josiane\nAvocat': 'Avocat',
    'Me Josiane\nAvocat est arrivée.': 'Avocat',
    'Vu Josiane\nNotaire ce matin.': 'Notaire',
    'Me Josiane\nHuissier ce matin.': 'Huissier',
    'Vu Josiane\nRef.': 'Ref',
    'Me Josiane\nTassvaux': 'Tassvaux',
    'c/ Josiane\nTassvaux': 'Tassvaux',
    'Me Josiane\nBarreau': 'Barreau',
    // « c/ » désigne une personne quelconque : « Huissier » reste son nom.
    'Affaire c/ Josiane\nHuissier': 'Huissier',
    'Affaire c/ Josiane\nNotaire.': 'Notaire',
  };
  for (final MapEntry(key: texte, value: nom) in masques.entries) {
    test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}
