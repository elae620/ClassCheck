import 'package:classcheck/core/models/presence.dart';

/// Statistiques d'assiduité calculées à partir des présences.
class Assiduite {
  const Assiduite(this.presences);
  final List<Presence> presences;

  int get nbPresents => presences.where((p) => p.statut == 'present').length;
  int get nbRetards => presences.where((p) => p.statut == 'retard').length;
  int get nbAbsences => presences.where((p) => p.statut == 'absent').length;

  /// Taux d'assiduité : (présents + retards) / total.
  double get taux => presences.isEmpty ? 1.0 : (nbPresents + nbRetards) / presences.length;

  int get tauxPourcent => (taux * 100).round();

  /// Taux par mois (clé : année*100 + mois), pour les barres de progression.
  Map<int, double> parMois() {
    final groupes = <int, List<Presence>>{};
    for (final p in presences) {
      final d = p.seance?.date ?? p.pointeA;
      if (d == null) continue;
      groupes.putIfAbsent(d.year * 100 + d.month, () => []).add(p);
    }
    return {for (final e in groupes.entries) e.key: Assiduite(e.value).taux};
  }
}
