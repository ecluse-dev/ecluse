// P2-1251, sonde de #1860 : un mot courant derrière un rôle reste masqué dès
// qu'autre chose qu'un verbe de la liste le suit. Noms inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _masques = [
  'La salariée Radio née Quorvaux est absente.',
  'La salariée Radio, née Quorvaux, est absente.',
  'La salariée Radio (née Quorvaux) est absente.',
  'La salariée Radio, épouse Quorvaux, est absente.',
  'La salariée Radio est née le 03/04/1970.',
  'La salariée Radio est l’épouse de M. Quorvaux.',
  'La salariée Radio\nNée le 03/04/1970',
  'Le client Radio, né le 03/04/1950, est venu.',
  'Le client Radio\nPrénom : Camille',
  'Le client Radio est venu.\nPrénom : Camille',
  'Client Radio\nCamille\n06 00 00 00 00',
  'La cliente De Radio habite 3 rue des Lilas.',
  'Le client Van Tiroir rappelle.',
  'Le client D’Armoire rappelle.',
  'La salariée Du Tiroir est absente.',
  'La salariée Radio é. est absente.',
  'La salariée Radio a. est absente.',
  'La salariée Radio quorvaux est absente.',
  'Le client Radio 06 00 00 00 00',
  'Le client Radio, 25300 Pontarlier',
  'La salariée Radio\u00a0: absente.',
  'La salariée Radio,\nCamille est absente.',
  'La salariée Radio dite Camille.',
  'La salariée Radio - Camille est absente.',
  'Le client Radio\nQuorvaux est venu.',
  'Le client Radio, Quorvaux est venu.',
  'La salariée de nuit Radio est absente.',
  'La Salariée Radio est absente.',
  'Clients Radio, Quorvaux, Gardère.',
];

const _lisibles = [
  'Le client Fauteuil est attendu.',
  'La salariée Radio est absente.',
  'Notre stagiaire Lavabo est cassé.',
  'Le client\u00a0Tiroir était fermé.',
];

void main() {
  test('un indice de nom garde le mot masqué et restaurable', () async {
    final restes = <String>[];
    for (final t in _masques) {
      final r = await Ecluse.redact(t);
      if (RegExp('Radio|Tiroir|Armoire|Lavabo').hasMatch(r.maskedText)) {
        restes.add(t);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
    expect(restes, isEmpty);
  });

  test('le mot suivi d\'un verbe de la liste reste lisible', () async {
    for (final t in _lisibles) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
  });
}
