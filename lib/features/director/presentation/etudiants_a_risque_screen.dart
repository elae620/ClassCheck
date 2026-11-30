import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/data/seance_repository.dart';
import 'package:classcheck/core/data/suivi_repository.dart';
import 'package:classcheck/core/models/etudiant_a_risque.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';

/// Maquette « D-Risque » : étudiants à risque.
class EtudiantsARisqueScreen extends ConsumerWidget {
  const EtudiantsARisqueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final risque = ref.watch(etudiantsARisqueProvider);
    final seuil = ref.watch(reglesProvider).valueOrNull?.seuilExclusion ?? 5;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Étudiants à risque', repli: '/directeur'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(etudiantsARisqueProvider),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    AppCard(
                      couleur: AppColors.lavande,
                      child: Row(
                        children: [
                          Expanded(child: Text('Seuil d\'exclusion', style: AppText.sousTitre)),
                          StatusPill(label: '$seuil absences'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    AsyncValueView<List<EtudiantARisque>>(
                      valeur: risque,
                      onReessayer: () => ref.invalidate(etudiantsARisqueProvider),
                      donnees: (liste) => liste.isEmpty
                          ? const VueVide(
                              message: 'Aucun étudiant à risque.', icone: Icons.verified_outlined)
                          : Column(
                              children: [
                                for (final r in liste) ...[
                                  AppCard(
                                    rayon: 22,
                                    couleur: r.depasse ? AppColors.rose : AppColors.jaune,
                                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(Fmt.nomCourt(r.nom), style: AppText.sousTitre),
                                              Text('${r.classe} · ${r.cours}',
                                                  style: AppText.petit),
                                            ],
                                          ),
                                        ),
                                        StatusPill(label: '${r.absences} abs.'),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                              ],
                            ),
                    ),
                    Text('Absences non justifiées, par cours. Rouge : seuil atteint.',
                        style: AppText.petit, textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
