import 'package:classcheck/core/models/presence.dart';
import 'package:classcheck/core/models/seance.dart';
import 'package:classcheck/core/utils/json.dart';

/// Ligne de `reclamations` (avec la présence contestée et sa séance).
class Reclamation {
  const Reclamation({
    required this.id,
    required this.presenceId,
    required this.etudiantId,
    required this.motif,
    required this.statut,
    required this.creeA,
    this.justificatif,
    this.avisEnseignant,
    this.commentaireDecision,
    this.decisionPar,
    this.decisionParNom,
    this.decisionParRole,
    this.etudiantNom,
    this.traiteA,
    this.presence,
  });

  static const colonnes =
      'id, presence_id, etudiant_id, motif, justificatif_url, statut, avis_enseignant, '
      'commentaire_decision, decision_par, traite_a, created_at, '
      'etudiant:etudiant_id(nom), decideur:decision_par(nom, role), '
      'presence:presence_id(id, seance_id, etudiant_id, statut, methode, pointe_a, justifiee, '
      'seance:seance_id(${Seance.colonnes}))';

  final String id;
  final String presenceId;
  final String etudiantId;
  final String motif;

  /// en_attente | acceptee | refusee | transmise
  final String statut;
  final DateTime creeA;
  final String? justificatif;
  final String? avisEnseignant;
  final String? commentaireDecision;
  final String? decisionPar;
  final String? decisionParNom;

  /// enseignant | directeur (auteur de la dernière décision).
  final String? decisionParRole;
  final String? etudiantNom;
  final DateTime? traiteA;
  final Presence? presence;

  Seance? get seance => presence?.seance;
  bool get enCours => statut == 'en_attente' || statut == 'transmise';

  /// Un recours est possible après un refus de l'enseignant (pas du directeur).
  bool get recoursPossible => statut == 'refusee' && decisionParRole != 'directeur';

  factory Reclamation.fromMap(Map<String, dynamic> m) {
    final p = m['presence'];
    return Reclamation(
      id: m['id'] as String,
      presenceId: m['presence_id'] as String,
      etudiantId: m['etudiant_id'] as String,
      motif: m['motif'] as String,
      statut: m['statut'] as String,
      creeA: dateLocale(m['created_at']) ?? DateTime.now(),
      justificatif: m['justificatif_url'] as String?,
      avisEnseignant: m['avis_enseignant'] as String?,
      commentaireDecision: m['commentaire_decision'] as String?,
      decisionPar: m['decision_par'] as String?,
      decisionParNom: nomImbrique(m['decideur']),
      decisionParRole: (m['decideur'] as Map?)?['role'] as String?,
      etudiantNom: nomImbrique(m['etudiant']),
      traiteA: dateLocale(m['traite_a']),
      presence: p is Map ? Presence.fromMap(p.cast<String, dynamic>()) : null,
    );
  }

  String get libelleStatut => switch (statut) {
        'en_attente' => 'En attente',
        'acceptee' => 'Acceptée',
        'refusee' => 'Refusée',
        'transmise' => 'Transmise au directeur',
        _ => statut,
      };
}
