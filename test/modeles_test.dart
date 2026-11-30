import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:classcheck/core/models/auto_declaration.dart';
import 'package:classcheck/core/models/cours.dart';
import 'package:classcheck/core/models/notification_app.dart';
import 'package:classcheck/core/models/regles.dart';
import 'package:classcheck/core/models/seance.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/utils/json.dart';
import 'package:classcheck/core/widgets/status_pill.dart';
import 'package:classcheck/features/director/domain/periode.dart';
import 'package:classcheck/features/student/domain/pointage.dart';

/// Tests des modèles et aides extraits lors de la réorganisation (un concept par fichier).
void main() {
  final seance = Seance.fromMap({
    'id': 's1',
    'date': '2026-11-12',
    'heure_debut': '10:00:00',
    'heure_fin': '12:00:00',
    'statut': 'planifiee',
    'cours': {
      'id': 'c1',
      'nom': 'Développement mobile Flutter',
      'nom_court': 'Flutter',
      'classe': 'DSI 2'
    },
  });

  test('libellés de séance', () {
    expect(Seance.titreCourt(seance), 'Flutter · 12 nov');
    expect(Seance.titreAvecHeure(seance), 'Flutter · 12 nov · 10:00');
    expect(Seance.titreCourt(null), 'Séance');
  });

  test('aides JSON', () {
    expect(dateLocale(null), isNull);
    expect(dateLocale('2026-11-20T09:00:00Z')!.isUtc, isFalse);
    expect(nomImbrique({'nom': 'M. Karim'}), 'M. Karim');
    expect(nomImbrique(null), isNull);
  });

  test('règles : lecture et copie partielle', () {
    final r = Regles.fromMap({'seuil_exclusion': 4, 'seuil_visage': 0.9});
    expect(r.seuilExclusion, 4);
    expect(r.votesVisage, 2); // valeur par défaut
    final r2 = r.copier(votesVisage: 3);
    expect(r2.votesVisage, 3);
    expect(r2.seuilExclusion, 4);
  });

  test('cours, auto-déclaration, notification', () {
    final c = Cours.fromMap({
      'id': 'c1',
      'nom': 'Réseaux informatiques',
      'nom_court': 'Réseaux',
      'classe': 'DSI 2',
      'enseignant': {'nom': 'Mme Salma'},
    });
    expect(c.enseignantNom, 'Mme Salma');
    final d = AutoDeclaration.fromMap({
      'id': 'a1',
      'seance_id': 's1',
      'etudiant_id': 'e1',
      'type': 'retard',
      'motif': 'Transport',
      'statut': 'en_attente',
      'created_at': '2026-11-20T09:00:00Z',
      'etudiant': {'nom': 'Omar Haddad'},
    });
    expect(d.libelleType, 'Retard');
    expect(d.etudiantNom, 'Omar Haddad');
    final n = NotificationApp.fromMap({
      'id': 'n1',
      'titre': 'Réclamation acceptée',
      'message': 'ok',
      'lu': false,
      'created_at': '2026-11-20T09:00:00Z',
      'type': 'reclamation',
    });
    expect(n.lu, isFalse);
  });

  test('pointage : réponse du serveur et compteur', () {
    expect(const ReponsePointage({'ok': false, 'erreur': 'qr_expire'}).erreur, 'qr_expire');
    expect(const ReponsePointage({'ok': true}).ok, isTrue);
    expect(const CompteurSeance(24, 30).presents, 24);
  });

  test('période : filtre des statistiques', () {
    expect(Periode.tout.filtre().debut, isNull);
    final mois = Periode.mois.filtre(classe: 'DSI 2');
    expect(mois.fin!.difference(mois.debut!).inDays, 30);
    expect(mois.classe, 'DSI 2');
  });

  testWidgets('étiquette de statut d\'une demande', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Column(children: [
        StatusPill.demande('en_attente'),
        StatusPill.demande('validee'),
        StatusPill.demande('transmise'),
      ]),
    ));
    expect(find.text('En attente'), findsOneWidget);
    expect(find.text('Acceptée'), findsOneWidget);
    expect(StatusPill.demande('refusee').couleur, AppColors.rose);
  });
}
