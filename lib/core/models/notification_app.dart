import 'package:classcheck/core/utils/json.dart';

/// Ligne de `notifications`.
class NotificationApp {
  const NotificationApp({
    required this.id,
    required this.titre,
    required this.message,
    required this.lu,
    required this.creeA,
    this.type,
  });

  final String id;
  final String titre;
  final String message;
  final bool lu;
  final DateTime creeA;

  /// seuil | reclamation | auto_declaration
  final String? type;

  factory NotificationApp.fromMap(Map<String, dynamic> m) => NotificationApp(
        id: m['id'] as String,
        titre: m['titre'] as String,
        message: m['message'] as String,
        lu: (m['lu'] ?? false) as bool,
        creeA: dateLocale(m['created_at']) ?? DateTime.now(),
        type: m['type'] as String?,
      );
}
