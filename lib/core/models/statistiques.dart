/// Statistiques de présence renvoyées par la fonction SQL `stats_presences`.
library;

/// Résultat de la RPC `stats_presences`.
class StatsPresences {
  const StatsPresences({
    required this.total,
    required this.taux,
    required this.nbSeances,
    required this.retards,
    required this.parClasse,
    required this.parCours,
    required this.etudiants,
  });

  final int total;
  final double taux;
  final int nbSeances;
  final int retards;
  final List<StatGroupe> parClasse;
  final List<StatGroupe> parCours;
  final List<StatEtudiant> etudiants;

  int get tauxPourcent => (taux * 100).round();

  factory StatsPresences.fromMap(Map<String, dynamic> m) {
    List<Map<String, dynamic>> liste(Object? v) =>
        [for (final e in (v as List? ?? const [])) (e as Map).cast<String, dynamic>()];
    return StatsPresences(
      total: (m['total'] as num? ?? 0).toInt(),
      taux: (m['taux'] as num? ?? 1).toDouble(),
      nbSeances: (m['nb_seances'] as num? ?? 0).toInt(),
      retards: (m['retards'] as num? ?? 0).toInt(),
      parClasse: [
        for (final c in liste(m['par_classe']))
          StatGroupe(libelle: c['classe'] as String, taux: (c['taux'] as num).toDouble()),
      ],
      parCours: [
        for (final c in liste(m['par_cours']))
          StatGroupe(
            id: c['cours_id'] as String?,
            libelle: '${c['cours']} · ${c['classe']}',
            taux: (c['taux'] as num).toDouble(),
            seances: (c['seances'] as num? ?? 0).toInt(),
          ),
      ],
      etudiants: [for (final e in liste(m['etudiants'])) StatEtudiant.fromMap(e)],
    );
  }
}

/// Taux de présence d'un groupe (classe ou cours).
class StatGroupe {
  const StatGroupe({required this.libelle, required this.taux, this.id, this.seances = 0});
  final String? id;
  final String libelle;
  final double taux;
  final int seances;
}

/// Ligne par étudiant renvoyée par `stats_presences`.
class StatEtudiant {
  const StatEtudiant({
    required this.id,
    required this.nom,
    required this.classe,
    required this.presents,
    required this.retards,
    required this.absences,
    required this.absencesNonJustifiees,
    required this.total,
  });

  final String id;
  final String nom;
  final String classe;
  final int presents;
  final int retards;
  final int absences;
  final int absencesNonJustifiees;
  final int total;

  double get taux => total == 0 ? 1 : (presents + retards) / total;

  factory StatEtudiant.fromMap(Map<String, dynamic> m) => StatEtudiant(
        id: m['etudiant_id'] as String,
        nom: (m['nom'] ?? 'Étudiant') as String,
        classe: (m['classe'] ?? '') as String,
        presents: (m['presents'] as num).toInt(),
        retards: (m['retards'] as num).toInt(),
        absences: (m['absences'] as num).toInt(),
        absencesNonJustifiees: (m['absences_nj'] as num).toInt(),
        total: (m['total'] as num).toInt(),
      );
}

/// Filtre des statistiques (période, classe, cours).
class FiltreStats {
  const FiltreStats({this.debut, this.fin, this.classe, this.coursId});
  final DateTime? debut;
  final DateTime? fin;
  final String? classe;
  final String? coursId;

  @override
  bool operator ==(Object other) =>
      other is FiltreStats &&
      other.debut == debut &&
      other.fin == fin &&
      other.classe == classe &&
      other.coursId == coursId;

  @override
  int get hashCode => Object.hash(debut, fin, classe, coursId);
}
