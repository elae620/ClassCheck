import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:classcheck/core/supabase/timeout_client.dart';
import 'package:classcheck/core/utils/messages_erreur.dart';

void main() {
  group('Messages d\'erreur réseau', () {
    test('erreur de la capture : AuthRetryableFetchException « Connection timed out »', () {
      final e = AuthRetryableFetchException(
        message: 'ClientException with SocketException: Connection timed out '
            '(OS Error: Connection timed out, errno = 110), address = x.supabase.co, port = 40408, '
            'uri=https://x.supabase.co/auth/v1/signup?',
      );
      expect(messageErreur(e), messageReseau);
      expect(messageErreur(e), isNot(contains('SocketException')));
    });

    test('pas d\'Internet / DNS / délai', () {
      expect(messageErreur(const SocketException('Failed host lookup')), messageReseau);
      expect(messageErreur(TimeoutException('x')), messageReseau);
      expect(
          messageErreur(http.ClientException('${TimeoutClient.marqueur} (20 s)')), messageReseau);
    });

    test('les autres erreurs d\'authentification restent précises', () {
      expect(messageErreur(const AuthException('Invalid login credentials')),
          'E-mail ou mot de passe incorrect.');
      expect(messageErreur(const AuthException('User already registered')),
          'Un compte existe déjà avec cet e-mail.');
      expect(messageErreur(const AuthException('email rate limit exceeded')),
          contains('e-mails de confirmation'));
    });
  });

  group('TimeoutClient', () {
    test('une requête trop lente échoue après le délai au lieu de bloquer', () async {
      final lent = MockClient((_) async {
        await Future<void>.delayed(const Duration(seconds: 5));
        return http.Response('{}', 200);
      });
      final client = TimeoutClient(interne: lent, delai: const Duration(milliseconds: 100));
      final chrono = Stopwatch()..start();
      await expectLater(client.get(Uri.parse('https://x.supabase.co/auth/v1/signup')),
          throwsA(isA<http.ClientException>()));
      expect(chrono.elapsedMilliseconds, lessThan(2000));
    });

    test('une requête normale passe', () async {
      final client = TimeoutClient(interne: MockClient((_) async => http.Response('ok', 200)));
      expect((await client.get(Uri.parse('https://x.supabase.co'))).body, 'ok');
    });
  });
}
