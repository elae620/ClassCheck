import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/data/seance_repository.dart';
import 'package:classcheck/core/models/regles.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/director/data/director_repository.dart';

/// Maquette « D-Regles » : règles de l'établissement.
class ReglesScreen extends ConsumerStatefulWidget {
  const ReglesScreen({super.key});

  @override
  ConsumerState<ReglesScreen> createState() => _ReglesScreenState();
}

class _ReglesScreenState extends ConsumerState<ReglesScreen> {
  Regles? _r;
  bool _envoi = false;

  Future<void> _enregistrer() async {
    setState(() => _envoi = true);
    final ok = await executerAction(
      context,
      () => ref.read(directorRepositoryProvider).enregistrerRegles(_r!),
      succes: 'Règles enregistrées (tracé dans l\'audit).',
    );
    if (!mounted) return;
    setState(() => _envoi = false);
    if (ok) ref.invalidate(reglesProvider);
  }

  Widget _compteur(String libelle, int valeur, int min, int max, int pas, ValueChanged<int> f) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
      child: Row(
        children: [
          Expanded(child: Text(libelle, style: AppText.corps)),
          RoundIconButton(
            icone: Icons.remove,
            taille: 36,
            couleur: AppColors.puce,
            onPressed: valeur - pas >= min ? () => f(valeur - pas) : null,
          ),
          SizedBox(
            width: 44,
            child: Text('$valeur', textAlign: TextAlign.center, style: AppText.sousTitre),
          ),
          RoundIconButton(
            icone: Icons.add,
            taille: 36,
            couleur: AppColors.puce,
            onPressed: valeur + pas <= max ? () => f(valeur + pas) : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final regles = ref.watch(reglesProvider);
    _r ??= regles.valueOrNull;
    final r = _r;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Règles de l\'établissement', repli: '/directeur'),
            Expanded(
              child: r == null
                  ? const Chargement()
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      children: [
                        _compteur('Seuil d\'exclusion (absences)', r.seuilExclusion, 1, 30, 1,
                            (v) => setState(() => _r = r.copier(seuilExclusion: v))),
                        const SizedBox(height: 10),
                        _compteur('Fenêtre de pointage (minutes)', r.fenetrePointage, 5, 60, 5,
                            (v) => setState(() => _r = r.copier(fenetrePointage: v))),
                        const SizedBox(height: 10),
                        _compteur('Renouvellement du QR (secondes)', r.renouvellementQr, 10, 120, 5,
                            (v) => setState(() => _r = r.copier(renouvellementQr: v))),
                        const SizedBox(height: 10),
                        AppCard(
                          couleur: AppColors.menthe,
                          padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Vérification du visage',
                                        style: AppText.sousTitre.copyWith(fontSize: 13)),
                                    Text('Obligatoire au pointage', style: AppText.petit),
                                  ],
                                ),
                              ),
                              Switch(
                                value: r.visageObligatoire,
                                onChanged: (v) =>
                                    setState(() => _r = r.copier(visageObligatoire: v)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text('Reconnaissance faciale (avancé)', style: AppText.sousTitre),
                        const SizedBox(height: 8),
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text('Seuil de distance', style: AppText.corps)),
                                  Text(r.seuilVisage.toStringAsFixed(2), style: AppText.sousTitre),
                                ],
                              ),
                              Slider(
                                value: r.seuilVisage.clamp(0.6, 1.3),
                                min: 0.6,
                                max: 1.3,
                                divisions: 14,
                                onChanged: (v) => setState(() => _r = r.copier(seuilVisage: v)),
                              ),
                              Text('Plus bas = plus strict (moins de fraudes, plus de refus).',
                                  style: AppText.petit),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        _compteur('Captures devant reconnaître le visage (sur 5)', r.votesVisage, 1,
                            5, 1, (v) => setState(() => _r = r.copier(votesVisage: v))),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: PillButton(
                label: 'Enregistrer les règles',
                chargement: _envoi,
                onPressed: r == null ? null : _enregistrer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
