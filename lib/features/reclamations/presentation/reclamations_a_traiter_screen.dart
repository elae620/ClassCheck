import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:classcheck/core/data/suivi_repository.dart';
import 'package:classcheck/core/models/reclamation.dart';
import 'package:classcheck/core/models/seance.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';

/// Maquette « T-Reclamations » : liste des réclamations à traiter (enseignant et directeur).
class ReclamationsATraiterScreen extends ConsumerStatefulWidget {
  const ReclamationsATraiterScreen({super.key, this.directeur = false});
  final bool directeur;

  @override
  ConsumerState<ReclamationsATraiterScreen> createState() => _ReclamationsSuiviScreenState();
}

class _ReclamationsSuiviScreenState extends ConsumerState<ReclamationsATraiterScreen> {
  late String? _statut = widget.directeur ? 'transmise' : 'en_attente';

  @override
  Widget build(BuildContext context) {
    final liste = ref.watch(reclamationsProvider(_statut));
    final base = widget.directeur ? '/directeur' : '/enseignant';
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppBackHeader(titre: 'Réclamations', repli: base),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: PillTabs<String?>(
                options: [
                  if (widget.directeur) ('transmise', 'Litiges'),
                  ('en_attente', 'En attente'),
                  (null, 'Toutes'),
                ],
                valeur: _statut,
                onChanged: (s) => setState(() => _statut = s),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(reclamationsProvider(_statut)),
                child: AsyncValueView<List<Reclamation>>(
                  valeur: liste,
                  onReessayer: () => ref.invalidate(reclamationsProvider(_statut)),
                  donnees: (l) => l.isEmpty
                      ? ListView(children: const [
                          VueVide(message: 'Aucune réclamation.', icone: Icons.inbox_outlined),
                        ])
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          children: [
                            for (final r in l) ...[
                              AppCard(
                                rayon: 22,
                                onTap: () async {
                                  await context.push('$base/reclamation/${r.id}');
                                  ref.invalidate(reclamationsProvider(_statut));
                                },
                                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(Fmt.nomCourt(r.etudiantNom ?? 'Étudiant'),
                                              style: AppText.sousTitre.copyWith(fontSize: 13)),
                                          Text(Seance.titreAvecHeure(r.seance),
                                              style: AppText.petit),
                                        ],
                                      ),
                                    ),
                                    StatusPill.demande(r.statut),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.chevron_right),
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
