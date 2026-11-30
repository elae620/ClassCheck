import 'package:classcheck/core/models/seance.dart';
import 'package:classcheck/core/utils/json.dart';

/// Ligne de `auto_declarations`.
class AutoDeclaration {
  const AutoDeclaration({
    required this.id,
    required this.seanceId,
    required this.etudiantId,
    required this.type,
    required this.motif,
    required this.statut,
    required this.creeA,
    this.etudiantNom,
    this.seance,
  });

  static const colonnes = 'id, seance_id, etudiant_id, type, motif, statut, created_at, '
      'etudiant:etudiant_id(nom), seance:seance_id(${Seance.colonnes})';

  final String id;
  final String seanceId;
  final String etudiantId;

  /// retard | absence_justifiee
  final String type;
  final String motif;

  /// en_attente | validee | refusee
  final String statut;
  final DateTime creeA;
  final String? etudiantNom;
  final Seance? seance;

  String get libelleType => type == 'retard' ? 'Retard' : 'Absence';

  factory AutoDeclaration.fromMap(Map<String, dynamic> m) {
    final s = m['seance'];
    return AutoDeclaration(
      id: m['id'] as String,
      seanceId: m['seance_id'] as String,
      etudiantId: m['etudiant_id'] as String,
      type: m['type'] as String,
      motif: m['motif'] as String,
      statut: m['statut'] as String,
      creeA: dateLocale(m['created_at']) ?? DateTime.now(),
      etudiantNom: nomImbrique(m['etudiant']),
      seance: s is Map ? Seance.fromMap(s.cast<String, dynamic>()) : null,
    );
  }
}
