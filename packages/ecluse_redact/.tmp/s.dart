import 'package:ecluse_redact/ecluse_redact.dart';
Future<void> main() async {
  for (final t in ['Nom : Marchetti\nService : gériatrie','Nom de famille : Marchetti','Patronyme : Marchetti','NOM : MARCHETTI','Nom : Marchetti\nPlus tard, Marchetti a appelé.','Nom : Aspirine','- Nom : Marchetti','Nom : Doliprane','Nom : EHPAD Les Tilleuls','Nom : Marchetti, 82 ans','**Nom :** Marchetti']) {
    print('${t.replaceAll('\n','⏎')}  →  ${(await Ecluse.redact(t)).maskedText.replaceAll('\n','⏎')}');
  }
}
