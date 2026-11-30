import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/data/suivi_repository.dart';
import 'package:classcheck/core/models/statistiques.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';

/// Maquette « T-Stats » : statistiques par cours et par étudiant.
class StatistiquesScreen extends ConsumerStatefulWidget {
  const StatistiquesScreen({super.key});

  @override
  ConsumerState<StatistiquesScreen> createState() => _StatistiquesScreenState();
}

class _StatistiquesScreenState extends ConsumerState<StatistiquesScreen> {
  bool _parEtudiant = false;
  String? _coursId;

  @override
  Widget build(BuildContext context) {
    final tout = ref.watch(statsProvider(const FiltreStats()));
    final filtre = FiltreStats(coursId: _coursId);
    final stats = ref.watch(statsProvider(filtre));
    final cours = tout.valueOrNull?.parCours ?? const <StatGroupe>[];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Statistiques', repli: '/enseignant'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                children: [
                  PillTabs<bool>(
                    etirer: true,
                    options: const [(false, 'Par cours'), (true, 'Par étudiant')],
                    valeur: _parEtudiant,
                    onChanged: (v) => setState(() => _parEtudiant = v),
                  ),
                  if (cours.length > 1) ...[
                    const SizedBox(height: 8),
                    PillTabs<String?>(
                      options: [(null, 'Tous'), for (final c in cours) (c.id, c.libelle)],
                      valeur: _coursId,
                      onChanged: (c) => setState(() => _coursId = c),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: AsyncValueView<StatsPresences>(
                valeur: stats,
                onReessayer: () => ref.invalidate(statsProvider(filtre)),
                donnees: (s) => _parEtudiant ? _VueEtudiants(stats: s) : _VueCours(stats: s),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VueCours extends StatelessWidget {
  const _VueCours({required this.stats});
  final StatsPresences stats;

  @override
  Widget build(BuildContext context) {
    final groupes = stats.parCours.length > 1 ? stats.parCours : stats.parClasse;
    final top = stats.etudiants.where((e) => e.absences > 0).take(3).toList();
    const couleurs = [AppColors.menthe, AppColors.violet, AppColors.jaune, AppColors.rose];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                  libelle: 'Présence',
                  valeur: '${stats.tauxPourcent} %',
                  couleur: AppColors.menthe),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                  libelle: 'Séances', valeur: '${stats.nbSeances}', couleur: AppColors.lavande),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(stats.parCours.length > 1 ? 'Présence par cours' : 'Présence par groupe',
            style: AppText.sousTitre),
        const SizedBox(height: 10),
        if (groupes.isEmpty)
          const VueVide(message: 'Pas encore de séance clôturée.')
        else
          AppCard(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < groupes.length && i < 4; i++)
                  PillBar(
                    valeur: groupes[i].taux,
                    libelle: '${(groupes[i].taux * 100).round()} %',
                    legende: groupes[i].libelle.split(' · ').first,
                    couleur: couleurs[i % couleurs.length],
                    hauteur: 120,
                    largeur: 54,
                  ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        AppCard(
          couleur: AppColors.rose,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Plus d\'absences', style: AppText.petit),
              const SizedBox(height: 4),
              Text(
                top.isEmpty
                    ? 'Aucune absence'
                    : top.map((e) => '${Fmt.nomCourt(e.nom)} · ${e.absences}').join('  ·  '),
                style: AppText.sousTitre.copyWith(fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VueEtudiants extends StatelessWidget {
  const _VueEtudiants({required this.stats});
  final StatsPresences stats;

  @override
  Widget build(BuildContext context) {
    if (stats.etudiants.isEmpty) return const VueVide(message: 'Aucune donnée.');
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        for (final e in stats.etudiants) ...[
          AppCard(
            rayon: 20,
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(Fmt.nomCourt(e.nom), style: AppText.sousTitre.copyWith(fontSize: 13)),
                      Text(
                        '${e.presents} présences · ${e.retards} retards · ${e.absences} absences'
                        '${e.absences != e.absencesNonJustifiees ? ' (${e.absences - e.absencesNonJustifiees} justifiées)' : ''}',
                        style: AppText.petit,
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: '${(e.taux * 100).round()} %',
                  couleur: e.taux >= 0.9
                      ? AppColors.menthe
                      : (e.taux >= 0.75 ? AppColors.jaune : AppColors.rose),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
