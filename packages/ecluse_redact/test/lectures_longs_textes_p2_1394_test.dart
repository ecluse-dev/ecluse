import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Témoin posé à la place des détecteurs : note chaque vue lue, sans rien
/// détecter. Une vue de plus est une lecture de tout le document en plus.
class _Lectures implements Detector {
  final List<String> vues = [];

  @override
  String get name => 'temoin';

  @override
  DetectorTier get tier => DetectorTier.reference;

  @override
  Future<List<DetectedEntity>> detect(NormalizedText text) async {
    vues.add(text.normalized);
    return const [];
  }
}

/// P2-1394 : depuis P2-1223, une seule fin de ligne « … 9H » suivie de « 1. … »
/// faisait relire tout le document. Quand la ligne d'avant ne peut pas porter
/// un morceau d'identifiant, il n'y a rien à recoller : une seule lecture.
/// Textes et noms fabriqués.
void main() {
  Future<List<String>> vues(String texte) async {
    final temoin = _Lectures();
    await Ecluse.redact(texte, detectors: [temoin]);
    return temoin.vues;
  }

  const sansIdentifiant = {
    'heure en fin de ligne, puis numéro': 'DÉPART : 9H\n1. Zelgof',
    'phrase finie, puis heure': 'Repos calme.\n14h30 pansement refait.',
    'un seul chiffre, puis heure': 'Secteur 2\n8h Zelgof douche faite.',
    'deux chiffres, puis chambre': 'Vu à 14.\n212 : douche faite.',
    'CRLF': 'Repos calme.\r\n14h30 pansement refait.',
  };
  for (final cas in sansIdentifiant.entries) {
    test('${cas.key} : une seule lecture, lignes séparées', () async {
      final lues = await vues(cas.value);
      expect(lues, hasLength(1));
      expect(lues.single, contains('\n'));
    });
  }

  // Ici un identifiant coupé reste possible : la double lecture de P2-1223
  // demeure.
  const peutEtreCoupe = {
    'NIR, clé sur la ligne suivante': 'NIR 1 85 05 78 006 084\n91. Vu.',
    'clé coupée après « clé 9 »': 'NIR 1 85 05 78 006 084 clé 9\n1. Vu.',
    'trois chiffres sur la ligne': 'Bilan du 123.\n14h30 pansement.',
    'ligne de chiffres seuls': '12\n14: suite',
    'capitales sans « : »': 'CHAMBRE 4.\n14h30 pansement.',
  };
  for (final cas in peutEtreCoupe.entries) {
    test('${cas.key} : deux lectures, dont une recollée', () async {
      final lues = await vues(cas.value);
      expect(lues, hasLength(2));
      expect(lues.where((v) => !v.contains('\n')), hasLength(1));
    });
  }

  test('le numéro d\'une heure de prose reste lu en tête de ligne', () async {
    final r = await Ecluse.redact('Repos calme.\n8h00 Zelgof J. : RAS.');
    expect(r.maskedText, isNot(contains('Zelgof')));
  });
}
