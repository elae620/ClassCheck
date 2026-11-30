import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:classcheck/core/data/justificatifs_storage.dart';
import 'package:classcheck/core/data/suivi_repository.dart';
import 'package:classcheck/core/models/reclamation.dart';
import 'package:classcheck/core/models/seance.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';

/// Maquettes « T-Reclamations » (détail) et « D-Decision » (décision finale du directeur).
class ReclamationDetailScreen extends ConsumerStatefulWidget {
  const ReclamationDetailScreen({super.key, required this.id, this.directeur = false});
  final String id;
  final bool directeur;

  @override
  ConsumerState<ReclamationDetailScreen> createState() => _ReclamationDetailScreenState();
}

class _ReclamationDetailScreenState extends ConsumerState<ReclamationDetailScreen> {
  final _commentaire = TextEditingController();
  String? _enCours;

  @override
  void dispose() {
    _commentaire.dispose();
    super.dispose();
  }

  Future<void> _decider(String decision) async {
    if (_commentaire.text.trim().length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Ajoutez un commentaire : il est enregistré dans l\'audit.')));
      return;
    }
    setState(() => _enCours = decision);
    final ok = await executerAction(
      context,
      () => ref
          .read(suiviRepositoryProvider)
          .traiterReclamation(widget.id, decision, _commentaire.text),
      succes: 'Décision enregistrée. L\'étudiant est notifié.',
    );
    if (!mounted) return;
    setState(() => _enCours = null);
    if (ok) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final r = ref.watch(reclamationProvider(widget.id));
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppBackHeader(
              titre: widget.directeur ? 'Décision finale' : 'Réclamation',
              repli: widget.directeur ? '/directeur' : '/enseignant',
            ),
            Expanded(
              child: AsyncValueView<Reclamation>(
                valeur: r,
                onReessayer: () => ref.invalidate(reclamationProvider(widget.id)),
                donnees: (rec) => _contenu(rec),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _contenu(Reclamation rec) {
    final traitable = widget.directeur
        ? (rec.statut == 'transmise' || rec.statut == 'en_attente')
        : rec.statut == 'en_attente';
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              AppCard(
                couleur: AppColors.lavande,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(Fmt.nomCourt(rec.etudiantNom ?? 'Étudiant'), style: AppText.titre),
                          Text(Seance.titreAvecHeure(rec.seance), style: AppText.petit),
                        ],
                      ),
                    ),
                    widget.directeur && rec.statut == 'transmise'
                        ? const StatusPill(label: 'Litige', couleur: AppColors.rose)
                        : StatusPill.demande(rec.statut),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.directeur ? 'Motif de l\'étudiant' : 'Motif', style: AppText.petit),
                    const SizedBox(height: 4),
                    Text(rec.motif, style: AppText.corps),
                  ],
                ),
              ),
              if (rec.avisEnseignant != null) ...[
                const SizedBox(height: 12),
                AppCard(
                  couleur: AppColors.jaune,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Avis de l\'enseignant', style: AppText.petit),
                      const SizedBox(height: 4),
                      Text(rec.avisEnseignant!, style: AppText.corps),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Text('Justificatif (photo)', style: AppText.petit),
              ),
              if (rec.justificatif == null)
                const AppCard(child: Text('Aucun justificatif joint.'))
              else
                ref.watch(justificatifUrlProvider(rec.justificatif!)).when(
                      data: (url) => ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: InteractiveViewer(
                          child: Image.network(
                            url,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const AppCard(child: Text('Justificatif illisible (PDF ?)')),
                          ),
                        ),
                      ),
                      loading: () => const Chargement(),
                      error: (e, _) => const AppCard(child: Text('Justificatif inaccessible.')),
                    ),
              if (traitable) ...[
                const SizedBox(height: 14),
                PillField(
                  libelle:
                      widget.directeur ? 'Commentaire de décision' : 'Commentaire (obligatoire)',
                  controller: _commentaire,
                  lignes: 3,
                ),
              ] else if (rec.commentaireDecision != null) ...[
                const SizedBox(height: 12),
                AppCard(
                  couleur: AppColors.menthe,
                  child: Text('Décision : ${rec.commentaireDecision}', style: AppText.corps),
                ),
              ],
            ],
          ),
        ),
        if (traitable)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: widget.directeur
                ? Row(
                    children: [
                      Expanded(
                        child: PillButton(
                          label: rec.statut == 'transmise' ? 'Maintenir le refus' : 'Refuser',
                          variant: PillVariant.clair,
                          chargement: _enCours == 'refusee',
                          onPressed: _enCours == null ? () => _decider('refusee') : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: PillButton(
                          label: 'Accepter',
                          chargement: _enCours == 'acceptee',
                          onPressed: _enCours == null ? () => _decider('acceptee') : null,
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: PillButton(
                              label: 'Accepter',
                              chargement: _enCours == 'acceptee',
                              onPressed: _enCours == null ? () => _decider('acceptee') : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: PillButton(
                              label: 'Refuser',
                              variant: PillVariant.clair,
                              chargement: _enCours == 'refusee',
                              onPressed: _enCours == null ? () => _decider('refusee') : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      PillButton(
                        label: 'Transmettre au directeur',
                        variant: PillVariant.violet,
                        chargement: _enCours == 'transmise',
                        onPressed: _enCours == null ? () => _decider('transmise') : null,
                      ),
                    ],
                  ),
          ),
      ],
    );
  }
}
