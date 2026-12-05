import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-376 (5e reprise) : la partie locale accentuée n'est élargie vers la
/// gauche que sur des lettres (points, tirets et soulignés entre deux
/// lettres), et seulement si le caractère juste avant est un début de texte,
/// une espace, un saut de ligne ou l'un de `< ( [ : ; , « "`. Sinon, empan de
/// `main` : un identifiant collé (RPPS, NIR, IBAN, FINESS lu en lettres) ne
/// passe jamais en clair parce qu'un courriel l'avale (115 régressions de la
/// sonde sur #671). Données synthétiques.
void main() {
  const detecteur = EmailDetector();

  // Avant le début élargi : élargi (courriel entier).
  const admis = <String, String>{
    'léa.morel@exemple.fr': 'léa.morel@exemple.fr',
    'Contact : léa.morel@exemple.fr': 'léa.morel@exemple.fr',
    'à\nléa.morel@exemple.fr': 'léa.morel@exemple.fr',
    'à\tléa.morel@exemple.fr': 'léa.morel@exemple.fr',
    '<léa.morel@exemple.fr>': 'léa.morel@exemple.fr',
    '(léa.morel@exemple.fr)': 'léa.morel@exemple.fr',
    '[léa.morel@exemple.fr]': 'léa.morel@exemple.fr',
    'a;léa.morel@exemple.fr': 'léa.morel@exemple.fr',
    'a,léa.morel@exemple.fr': 'léa.morel@exemple.fr',
    '«léa.morel@exemple.fr»': 'léa.morel@exemple.fr',
    '"léa.morel@exemple.fr"': 'léa.morel@exemple.fr',
    'mailto:léa.morel@exemple.fr': 'léa.morel@exemple.fr',
    'Mail :léa.morel@exemple.fr': 'léa.morel@exemple.fr',
    'Hélène_morel@exemple.fr': 'Hélène_morel@exemple.fr',
    'zoé@exemple.fr': 'zoé@exemple.fr',
  };
  for (final e in admis.entries) {
    test('élargi : ${e.key}', () {
      expect(detecteur.detect(e.key).map((x) => x.value), [e.value]);
    });
  }

  // Un chiffre, « + », « % », « _ », « - », « . » ou un « : » collé juste avant
  // le début élargi : empan de `main` (la fin du courriel, coupée à l'accent).
  const refuses = <String, String>{
    '58Jérôme.Thérèse@exemple.fr': 'se@exemple.fr',
    '47604655-maëlys-lefèvre@mail.exemple.org': 'vre@mail.exemple.org',
    '47604655_Noël_Lagüe@exemple.fr': 'e@exemple.fr',
    '47604655+THÉRÈSE.noël@mail.exemple.org': 'l@mail.exemple.org',
    '47604655%léa.hébert@mail.exemple.org': 'bert@mail.exemple.org',
    '47604655.MAËLYS.FÈVE@exemple.fr': 'VE@exemple.fr',
    '47604655maëlys.crémieux@mail.exemple.org': 'mieux@mail.exemple.org',
    '1+léa.morel@exemple.fr': 'a.morel@exemple.fr',
    '1%léa.morel@exemple.fr': 'a.morel@exemple.fr',
    '1_léa.morel@exemple.fr': 'a.morel@exemple.fr',
    '1-léa.morel@exemple.fr': 'a.morel@exemple.fr',
    '1.léa.morel@exemple.fr': 'a.morel@exemple.fr',
    'postgres://jérôme:Sécurité2024@db.exemple.fr': '2024@db.exemple.fr',
    'redis://admin:Fève-Sécurité9@db.exemple.fr': '9@db.exemple.fr',
  };
  for (final e in refuses.entries) {
    test('empan de main : ${e.key}', () {
      expect(detecteur.detect(e.key).map((x) => x.value), [e.value]);
    });
  }

  // Un nom, une adresse ou un identifiant voisin garde son jeton : rien de
  // plus en clair que sur `main` (Ecluse.redact, ce que reçoit le LLM).
  const voisins = <String, String>{
    'RPPS : 142 265 703 58Jérôme.Thérèse@exemple.fr': '142 265 703 58',
    'NIR 2730118\n47604655-maëlys-lefèvre@mail.exemple.org': '2730118',
    'NIR 2850452\n70665611_Joël_Léger@exemple.fr': '2850452',
    'finess zéro sept huit cinq un quatre trois quatre six+ÉRIC.THÉRÈSE@exemple.fr':
        'six',
  };
  for (final e in voisins.entries) {
    test('identifiant voisin masqué : ${e.key.replaceAll('\n', '⏎')}',
        () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, isNot(contains('@')), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), e.key);
    });
  }
}
