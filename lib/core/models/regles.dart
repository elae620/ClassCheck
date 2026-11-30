/// Règles de l'établissement (ligne unique de la table `regles`).
class Regles {
  const Regles({
    this.seuilExclusion = 5,
    this.fenetrePointage = 15,
    this.renouvellementQr = 30,
    this.visageObligatoire = true,
    this.seuilVisage = 1.0,
    this.votesVisage = 2,
  });

  final int seuilExclusion;
  final int fenetrePointage;
  final int renouvellementQr;
  final bool visageObligatoire;
  final double seuilVisage;

  /// Nombre de captures de référence (sur 5) qui doivent reconnaître le visage.
  final int votesVisage;

  Regles copier({
    int? seuilExclusion,
    int? fenetrePointage,
    int? renouvellementQr,
    bool? visageObligatoire,
    double? seuilVisage,
    int? votesVisage,
  }) =>
      Regles(
        seuilExclusion: seuilExclusion ?? this.seuilExclusion,
        fenetrePointage: fenetrePointage ?? this.fenetrePointage,
        renouvellementQr: renouvellementQr ?? this.renouvellementQr,
        visageObligatoire: visageObligatoire ?? this.visageObligatoire,
        seuilVisage: seuilVisage ?? this.seuilVisage,
        votesVisage: votesVisage ?? this.votesVisage,
      );

  factory Regles.fromMap(Map<String, dynamic> m) => Regles(
        seuilExclusion: (m['seuil_exclusion'] ?? 5) as int,
        fenetrePointage: (m['fenetre_pointage'] ?? 15) as int,
        renouvellementQr: (m['renouvellement_qr'] ?? 30) as int,
        visageObligatoire: (m['visage_obligatoire'] ?? true) as bool,
        seuilVisage: ((m['seuil_visage'] ?? 1.0) as num).toDouble(),
        votesVisage: (m['votes_visage'] ?? 2) as int,
      );
}
