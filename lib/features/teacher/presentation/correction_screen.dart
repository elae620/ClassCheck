import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:classcheck/core/data/seance_repository.dart';
import 'package:classcheck/core/data/suivi_repository.dart';
import 'package:classcheck/core/models/presence.dart';
import 'package:classcheck/core/models/seance.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/teacher/data/teacher_repository.dart';
import 'package:classcheck/features/teacher/domain/etudiant_resume.dart';

/// Maquette « T-Correction » : correction manuelle avec motif obligatoire.
class CorrectionScreen extends ConsumerStatefulWidget {
  const CorrectionScreen({super.key, required this.seanceId, required this.etudiantId});
  final String seanceId;
  final String etudiantId;

  @override
  ConsumerState<CorrectionScreen> createState() => _CorrectionScreenState();
}

class _CorrectionScreenState extends ConsumerState<CorrectionScreen> {
  final _form = GlobalKey<FormState>();
  final _motif = TextEditingController();
  String? _statut;
  bool _envoi = false;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (_statut == null || !_form.currentState!.validate()) return;
    setState(() => _envoi = true);
    final ok = await executerAction(
      context,
      () => ref.read(suiviRepositoryProvider).corrigerPresence(
            seanceId: widget.seanceId,
            etudiantId: widget.etudiantId,
            statut: _statut!,
            motif: _motif.text,
          ),
      succes: 'Correction enregistrée dans le journal d\'audit.',
    );
    if (!mounted) return;
    setState(() => _envoi = false);
    if (ok) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final seance = ref.watch(seanceProvider(widget.seanceId)).valueOrNull;
    final presences = ref.watch(presencesEnDirectProvider(widget.seanceId)).valueOrNull ?? const [];
    final etudiants = seance == null
        ? const <EtudiantResume>[]
        : ref.watch(etudiantsClasseProvider(seance.classe)).valueOrNull ?? const [];
    final nom = etudiants.where((e) => e.id == widget.etudiantId).firstOrNull?.nom ?? 'Étudiant';
    final Presence? actuelle =
        presences.where((p) => p.etudiantId == widget.etudiantId).firstOrNull;
    final statutActuel = actuelle?.statut;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Correction manuelle', repli: '/enseignant'),
            Expanded(
              child: Form(
                key: _form,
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
                                Text(Fmt.nomCourt(nom), style: AppText.titre),
                                Text(Seance.titreAvecHeure(seance), style: AppText.petit),
                              ],
                            ),
                          ),
                          StatusPill.presence(statutActuel ?? 'attente'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text('Nouveau statut', style: AppText.petit),
                    ),
                    PillTabs<String?>(
                      etirer: true,
                      options: const [
                        ('present', 'Présent'),
                        ('retard', 'Retard'),
                        ('absent', 'Absent')
                      ],
                      valeur: _statut,
                      onChanged: (s) => setState(() => _statut = s),
                    ),
                    const SizedBox(height: 16),
                    PillField(
                      libelle: 'Motif obligatoire',
                      controller: _motif,
                      lignes: 3,
                      indice: 'Ex. : caméra du téléphone en panne',
                      validator: (v) =>
                          (v ?? '').trim().length < 3 ? 'Le motif est obligatoire' : null,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(Icons.shield_outlined,
                            size: 18, color: AppColors.texteSecondaire),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                              'Cette modification sera enregistrée dans le journal d\'audit.',
                              style: AppText.petit),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: PillButton(
                label: 'Enregistrer la correction',
                chargement: _envoi,
                onPressed: _statut == null || _statut == statutActuel ? null : _enregistrer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
