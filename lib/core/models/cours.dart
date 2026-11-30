/// Cours (gestion des emplois du temps).
class Cours {
  const Cours({
    required this.id,
    required this.nom,
    required this.nomCourt,
    required this.classe,
    this.salle,
    this.enseignantId,
    this.enseignantNom,
  });

  final String id;
  final String nom;
  final String nomCourt;
  final String classe;
  final String? salle;
  final String? enseignantId;
  final String? enseignantNom;

  factory Cours.fromMap(Map<String, dynamic> m) => Cours(
        id: m['id'] as String,
        nom: m['nom'] as String,
        nomCourt: (m['nom_court'] ?? m['nom']) as String,
        classe: m['classe'] as String,
        salle: m['salle'] as String?,
        enseignantId: m['enseignant_id'] as String?,
        enseignantNom: (m['enseignant'] as Map?)?['nom'] as String?,
      );
}
