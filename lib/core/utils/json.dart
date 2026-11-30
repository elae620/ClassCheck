/// Petites aides de lecture des réponses JSON de Supabase.
library;

/// Horodatage ISO 8601 (UTC) → date locale, ou null.
DateTime? dateLocale(Object? valeur) =>
    valeur == null ? null : DateTime.parse(valeur as String).toLocal();

/// Lit le champ `nom` d'un objet imbriqué (jointure PostgREST), ou null.
String? nomImbrique(Object? objet) => objet is Map ? objet['nom'] as String? : null;
