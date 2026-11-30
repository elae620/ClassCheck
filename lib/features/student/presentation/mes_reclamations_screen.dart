import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/models/reclamation.dart';
import 'package:classcheck/core/models/seance.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/student/data/demandes_repository.dart';

enum _FiltreRecl { toutes, enCours, closes }

/// Maquette « E-Reclamations » : suivi.
class MesReclamationsScreen extends ConsumerStatefulWidget {
  const MesReclamationsScreen({super.key});

  @override
  ConsumerState<MesReclamationsScreen> createState() => _MesReclamationsScreenState();
}

class _MesReclamationsScreenState extends ConsumerState<MesReclamationsScreen> {
  _FiltreRecl _filtre = _FiltreRecl.toutes;

  Future<void> _recours(Reclamation r) async {
    final motif = await demanderMotif(context,
        titre: 'Recours auprès du directeur', libelleBouton: 'Transmettre au directeur');
    if (motif == null || !mounted) return;
    final ok = await executerAction(
      context,
      () => ref.read(demandesRepositoryProvider).contester(r.id, motif),
      succes: 'Recours transmis au directeur.',
    );
    if (ok) ref.invalidate(mesReclamationsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final reclamations = ref.watch(mesReclamationsProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Mes réclamations', repli: '/etudiant'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: PillTabs<_FiltreRecl>(
                options: const [
                  (_FiltreRecl.toutes, 'Toutes'),
                  (_FiltreRecl.enCours, 'En cours'),
                  (_FiltreRecl.closes, 'Closes'),
                ],
                valeur: _filtre,
                onChanged: (f) => setState(() => _filtre = f),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(mesReclamationsProvider),
                child: AsyncValueView<List<Reclamation>>(
                  valeur: reclamations,
                  onReessayer: () => ref.invalidate(mesReclamationsProvider),
                  donnees: (toutes) {
                    final liste = toutes
                        .where((r) => switch (_filtre) {
                              _FiltreRecl.toutes => true,
                              _FiltreRecl.enCours => r.enCours,
                              _FiltreRecl.closes => !r.enCours,
                            })
                        .toList();
                    if (liste.isEmpty) {
                      return ListView(children: const [
                        VueVide(message: 'Aucune réclamation.', icone: Icons.inbox_outlined),
                      ]);
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        for (final r in liste) ...[
                          _CarteReclamation(reclamation: r, onRecours: () => _recours(r)),
                          const SizedBox(height: 10),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CarteReclamation extends StatelessWidget {
  const _CarteReclamation({required this.reclamation, required this.onRecours});
  final Reclamation reclamation;
  final VoidCallback onRecours;

  @override
  Widget build(BuildContext context) {
    final r = reclamation;
    final sous = switch (r.statut) {
      'en_attente' => 'Envoyée le ${Fmt.jourCourt(r.creeA)}',
      'transmise' => 'Recours en cours · le directeur examine votre dossier',
      _ => 'Traitée par ${r.decisionParNom ?? 'l\'établissement'}',
    };
    final peutRecours = r.recoursPossible;
    return AppCard(
      rayon: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(Seance.titreCourt(r.seance),
                    style: AppText.sousTitre.copyWith(fontSize: 13)),
              ),
              StatusPill.demande(r.statut),
            ],
          ),
          const SizedBox(height: 2),
          Text(sous, style: AppText.petit),
          if (r.commentaireDecision != null && !r.enCours) ...[
            const SizedBox(height: 6),
            Text('« ${r.commentaireDecision} »', style: AppText.secondaire),
          ],
          if (peutRecours) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: PillButton.petit(label: 'Faire un recours', onPressed: onRecours),
            ),
          ],
        ],
      ),
    );
  }
}
