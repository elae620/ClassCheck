import 'dart:async';

import 'package:http/http.dart' as http;

/// Client HTTP de Supabase avec un délai maximal par requête.
///
/// Sans lui, une requête sur un réseau mobile instable attend le délai du
/// système Android (≈ 2 min) : le bouton reste en chargement et l'utilisateur
/// croit l'application bloquée. Après [delai], la requête échoue avec une
/// [http.ClientException], traduite en message lisible par `messageErreur`.
class TimeoutClient extends http.BaseClient {
  TimeoutClient({http.Client? interne, this.delai = const Duration(seconds: 20)})
      : _interne = interne ?? http.Client();

  final http.Client _interne;
  final Duration delai;

  /// Préfixe reconnu par `messageErreur`.
  static const marqueur = 'delai_reseau_depasse';

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return _interne.send(request).timeout(
          delai,
          onTimeout: () => throw http.ClientException(
              '$marqueur (${delai.inSeconds} s) : ${request.url.host}', request.url),
        );
  }

  @override
  void close() => _interne.close();
}
