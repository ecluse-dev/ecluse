/// P2-1884 (principe B de P2-1858) : point d'entrée des règles « qui
/// remplacent », celles qui raccourcissent ou prennent la place d'une lecture.
///
/// Une telle règle est éteinte par défaut : un détecteur appelé seul lit comme
/// sans elle. La façade l'allume pour une première lecture ; si la règle a
/// joué, elle relit sans elle et réunit les deux (masqué et appris). Ce fichier
/// est interne (non exporté).
library;

import 'drapeaux.dart';

final Object cleRemplacements = Object();
final Object cleTemoinRemplacements = Object();

/// Vrai dès qu'une règle a joué pendant la lecture observée.
final class TemoinRemplacement {
  bool applique = false;
}

bool get remplacementsActifs => drapeau(cleRemplacements) == true;

void signaleRemplacement() => signale<TemoinRemplacement>(
    cleTemoinRemplacements, (temoin) => temoin.applique = true);
