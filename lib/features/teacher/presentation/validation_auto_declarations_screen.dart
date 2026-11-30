import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/data/suivi_repository.dart';
import 'package:classcheck/core/models/auto_declaration.dart';
import 'package:classcheck/core/models/seance.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';

/// Maquette « T-AutoDecl » : validation des auto-déclarations.
class ValidationAutoDeclarationsScreen extends ConsumerWidget {
  const ValidationAutoDeclarationsScreen({super.key});

  Future<void> _traiter(
      BuildContext context, WidgetRef ref, AutoDeclaration d, bool valider) async {
    String? motif;
    if (!valider) {
      motif = await demanderMotif(context, titre: 'Motif du refus', libelleBouton: 'Refuser');
      if (motif == null) return;
    }
    if (!context.mounted) return;
    final ok = await executerAction(
      context,
      () => ref
          .read(suiviRepositoryProvider)
          .traiterAutoDeclaration(d.id, valider: valider, motif: motif),
      succes: valider ? 'Déclaration validée.' : 'Déclaration refusée.',
    );
    if (ok) ref.invalidate(autoDeclarationsEnAttenteProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final decl = ref.watch(autoDeclarationsEnAttenteProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Auto-déclarations', repli: '/enseignant'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(autoDeclarationsEnAttenteProvider),
                child: AsyncValueView<List<AutoDeclaration>>(
                  valeur: decl,
                  onReessayer: () => ref.invalidate(autoDeclarationsEnAttenteProvider),
                  donnees: (liste) => liste.isEmpty
                      ? ListView(children: const [
                          VueVide(message: 'Aucune déclaration en attente.', icone: Icons.done_all),
                        ])
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          children: [
                            for (final d in liste) ...[
                              AppCard(
                                couleur: d.type == 'retard' ? AppColors.jaune : AppColors.lavande,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(Fmt.nomCourt(d.etudiantNom ?? 'Étudiant'),
                                              style: AppText.sousTitre),
                                        ),
                                        StatusPill(label: d.libelleType),
                                      ],
                                    ),
                                    Text(Seance.titreAvecHeure(d.seance), style: AppText.petit),
                                    const SizedBox(height: 6),
                                    Text(d.motif, style: AppText.corps),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        PillButton.petit(
                                          label: 'Valider',
                                          onPressed: () => _traiter(context, ref, d, true),
                                        ),
                                        const SizedBox(width: 8),
                                        PillButton.petit(
                                          label: 'Refuser',
                                          variant: PillVariant.clair,
                                          onPressed: () => _traiter(context, ref, d, false),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
