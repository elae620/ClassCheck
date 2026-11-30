import 'package:classcheck/core/utils/json.dart';

/// Ligne du journal d'audit.
class EntreeAudit {
  const EntreeAudit({
    required this.id,
    required this.action,
    required this.creeA,
    required this.details,
    this.acteurNom,
    this.motif,
  });

  final int id;
  final String action;
  final DateTime creeA;
  final Map<String, dynamic> details;
  final String? acteurNom;
  final String? motif;

  factory EntreeAudit.fromMap(Map<String, dynamic> m) => EntreeAudit(
        id: (m['id'] as num).toInt(),
        action: m['action'] as String,
        creeA: dateLocale(m['created_at']) ?? DateTime.now(),
        details: ((m['details'] as Map?) ?? const {}).cast<String, dynamic>(),
        acteurNom: nomImbrique(m['acteur']),
        motif: m['motif'] as String?,
      );

  bool get estCorrection => action == 'correction_presence';
  bool get estDecision => action.startsWith('decision_') || action == 'regles_modifiees';

  String get libelle => switch (action) {
        'correction_presence' => 'Correction de présence',
        'decision_reclamation' => 'Décision de réclamation',
        'decision_auto_declaration' => 'Décision d\'auto-déclaration',
        'pointage_valide' => 'Pointage validé',
        'pointage_refuse' => 'Pointage refusé',
        'seance_ouverte' => 'Séance ouverte',
        'seance_cloturee' => 'Séance clôturée',
        'visage_enregistre' => 'Visage enregistré',
        'visage_reenregistre' => 'Visage réenregistré',
        'visage_refuse' => 'Visage refusé',
        'regles_modifiees' => 'Règles modifiées',
        'compte_modifie' => 'Compte modifié',
        'compte_cree' => 'Compte créé',
        _ => action,
      };
}
