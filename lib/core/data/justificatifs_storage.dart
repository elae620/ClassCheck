import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:classcheck/core/supabase/supabase_providers.dart';

/// Photos des justificatifs de réclamation (bucket privé `justificatifs`).
///
/// Les politiques Storage imposent le dossier `<id de l'étudiant>/` à l'envoi,
/// et limitent la lecture à l'étudiant, à l'enseignant du cours et au directeur.
class JustificatifsStorage {
  JustificatifsStorage(this._db);
  final SupabaseClient _db;

  static const bucket = 'justificatifs';

  /// Envoie la photo et renvoie son chemin (stocké dans `reclamations.justificatif_url`).
  Future<String> envoyer(Uint8List octets, {String extension = 'jpg'}) async {
    final chemin =
        '${_db.auth.currentUser!.id}/${DateTime.now().millisecondsSinceEpoch}.$extension';
    await _db.storage.from(bucket).uploadBinary(
          chemin,
          octets,
          fileOptions: FileOptions(contentType: extension == 'png' ? 'image/png' : 'image/jpeg'),
        );
    return chemin;
  }

  /// URL temporaire (1 h) pour afficher un justificatif.
  Future<String> urlSignee(String chemin) => _db.storage.from(bucket).createSignedUrl(chemin, 3600);
}

final justificatifsStorageProvider =
    Provider<JustificatifsStorage>((ref) => JustificatifsStorage(ref.watch(supabaseProvider)));

/// URL d'affichage d'un justificatif (clé : son chemin dans le bucket).
final justificatifUrlProvider = FutureProvider.autoDispose.family<String, String>(
  (ref, chemin) => ref.watch(justificatifsStorageProvider).urlSignee(chemin),
);
