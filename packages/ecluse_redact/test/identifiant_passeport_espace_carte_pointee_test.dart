import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1408 : passeport écrit avec des blancs, carte bancaire écrite avec des
/// points, derrière leur étiquette. Valeurs inventées ; la forme du passeport
/// (deux chiffres, deux lettres, cinq chiffres) est supposée. Les cartes à
/// clé juste sont calculées.
String _luhn(String tete) {
  var somme = 0;
  for (var i = 0; i < tete.length; i++) {
    var c = int.parse(tete[tete.length - 1 - i]) * (i.isEven ? 2 : 1);
    if (c > 9) c -= 9;
    somme += c;
  }
  return '$tete${(10 - somme % 10) % 10}';
}

String _groupes(String v, List<int> tailles) {
  final sortie = <String>[];
  var i = 0;
  for (final n in tailles) {
    sortie.add(v.substring(i, i + n));
    i += n;
  }
  return sortie.join('.');
}

void main() {
  for (final etiquette in [
    'Passeport',
    'passeport n°',
    'N° de passeport :',
    'PASSEPORT :',
    'Son passeport est le',
  ]) {
    for (final valeur in [
      '24 RT 58317',
      '24\u00A0RT\u00A058317',
      '24\u202FRT 58317',
      '24-RT-58317',
      '24 rt 58317',
    ]) {
      final texte = '$etiquette $valeur.';
      test('passeport masqué : $texte', () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains('58317')));
        expect(
          r.maskedText,
          isNot(
            contains(
              RegExp(r'(?<![A-Za-z])rt(?![A-Za-z])', caseSensitive: false),
            ),
          ),
          reason: r.maskedText,
        );
        expect(r.entities.single.type, EntityType.pieceIdentite);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  }

  for (final serie in ['LA', 'DE', 'DU', 'EN', 'ET', 'AN']) {
    test('passeport masqué, série « $serie »', () async {
      final r = await Ecluse.redact('Passeport n° 24 $serie 58317.');
      expect(r.maskedText, 'Passeport n° [PIECE_IDENTITE_1].');
    });
  }

  test('passeport masqué derrière un « n° » doublé', () async {
    for (final valeur in ['24 RT 58317', '24RT58317']) {
      final r = await Ecluse.redact('passeport n° n° $valeur.');
      expect(r.maskedText, 'passeport n° n° [PIECE_IDENTITE_1].');
    }
  });

  final visa = _groupes(_luhn('427183650942716'), [4, 4, 4, 4]);
  final amex = _groupes(_luhn('37194620583174'), [4, 6, 5]);
  const fausse = '4271.8365.0942.7160';
  for (final etiquette in [
    'carte',
    'Carte bancaire :',
    'CB',
    'Numéro de carte',
    'carte n°',
    'Numéro de carte : ',
    'Son numéro de carte est le',
    'Merci de noter : carte n°',
  ]) {
    for (final valeur in [visa, amex, fausse]) {
      final texte = '$etiquette $valeur.';
      test('carte masquée : $texte', () async {
        final r = await Ecluse.redact(texte);
        expect(
          r.maskedText,
          isNot(contains(RegExp(r'\d{3}'))),
          reason: r.maskedText,
        );
        // À clé fausse derrière « numéro de carte », le numéro était déjà lu
        // comme un identifiant étiqueté : il le reste.
        expect(
          r.entities.single.type,
          valeur == fausse && etiquette.contains(RegExp('um[ée]ro'))
              ? anyOf(EntityType.carteBancaire, EntityType.identifiant)
              : EntityType.carteBancaire,
        );
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  }

  // Sonde de la PR #2030 : le complément collé au numéro ne repart jamais en
  // clair, ni quand des blancs coupent la forme autrement que la nouvelle règle.
  for (final etiquette in [
    'SSN :',
    'Numéro de sécurité sociale :',
    'N° de titre de séjour',
    'Passport No.',
    'Driver license number',
  ]) {
    for (final valeur in [
      '12AB34567-8901',
      '12AB34567.001',
      '12AB34567/12',
      '12AB34567-25-000123',
      '75CD12345/2',
      '12-AB34567-8901',
      '12 AB34567 8901',
      '12AB 34567 8901',
      '12 AB 34567-8901',
      '12-AB-34567-89',
    ]) {
      test('complément masqué : $etiquette $valeur', () async {
        final texte = '$etiquette $valeur';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, '$etiquette [PIECE_IDENTITE_1]');
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  }

  test(
    'séparateurs mêlés : aucun fragment masqué avant n’est relâché',
    () async {
      final r = await Ecluse.redact('SSN : 38_NY-46092 , Julie Quorvaux');
      expect(r.maskedText, isNot(contains('46092')));
    },
  );

  for (final temoin in [
    'Passeport 12 de 450 pages à relire',
    'Passeport : 12 au 15 du mois',
    'Voir le § 1.2.3.4 du protocole, carte des repas.',
    'Carte des repas : 2026.2027.2028 couverts',
    'Carte 1234.567 en stock',
    'La carte 2.4.1 du logiciel est installée.',
  ]) {
    test('lisible : $temoin', () async {
      expect((await Ecluse.redact(temoin)).maskedText, temoin);
    });
  }
}
