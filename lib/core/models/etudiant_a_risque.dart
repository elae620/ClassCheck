/// Ligne de `etudiants_a_risque()`.
class EtudiantARisque {
  const EtudiantARisque({
    required this.etudiantId,
    required this.nom,
    required this.classe,
    required this.cours,
    required this.absences,
    required this.seuil,
  });

  final String etudiantId;
  final String nom;
  final String classe;
  final String cours;
  final int absences;
  final int seuil;

  bool get depasse => absences >= seuil;

  factory EtudiantARisque.fromMap(Map<String, dynamic> m) => EtudiantARisque(
        etudiantId: m['etudiant_id'] as String,
        nom: (m['nom'] ?? '') as String,
        classe: (m['classe'] ?? '') as String,
        cours: (m['cours'] ?? '') as String,
        absences: (m['absences'] as num).toInt(),
        seuil: (m['seuil'] as num).toInt(),
      );
}
