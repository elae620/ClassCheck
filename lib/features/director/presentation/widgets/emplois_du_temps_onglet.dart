import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/models/cours.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/utils/validateurs.dart';
import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/auth/domain/profil.dart';
import 'package:classcheck/features/director/data/director_repository.dart';

/// Onglet « Emplois du temps » : cours et planification des séances.
class EmploisDuTempsOnglet extends ConsumerWidget {
  const EmploisDuTempsOnglet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cours = ref.watch(coursProvider);
    return Column(
      children: [
        Expanded(
          child: AsyncValueView<List<Cours>>(
            valeur: cours,
            onReessayer: () => ref.invalidate(coursProvider),
            donnees: (liste) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                if (liste.isEmpty) const VueVide(message: 'Aucun cours.'),
                for (final c in liste) ...[
                  AppCard(
                    rayon: 22,
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${c.nomCourt} · ${c.classe}',
                                  style: AppText.sousTitre.copyWith(fontSize: 13)),
                              Text('${c.enseignantNom ?? 'Sans enseignant'} · ${c.salle ?? '—'}',
                                  style: AppText.petit),
                            ],
                          ),
                        ),
                        PillButton.petit(
                            label: 'Planifier', onPressed: () => _planifier(context, ref, c)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: PillButton(
            label: 'Nouveau cours',
            icone: Icons.add,
            onPressed: () => _nouveauCours(context, ref),
          ),
        ),
      ],
    );
  }

  Future<void> _planifier(BuildContext context, WidgetRef ref, Cours c) async {
    var date = Fmt.aujourdhui();
    var debut = const TimeOfDay(hour: 10, minute: 0);
    var fin = const TimeOfDay(hour: 12, minute: 0);
    var semaines = 4;
    final salle = TextEditingController(text: c.salle ?? '');
    String h(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.fond,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Planifier · ${c.nomCourt} ${c.classe}', style: AppText.entete),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: PillButton(
                      label: '${Fmt.joursCourts[date.weekday - 1]} ${Fmt.jourCourt(date)}',
                      variant: PillVariant.clair,
                      icone: Icons.event,
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: date,
                          firstDate: Fmt.aujourdhui().subtract(const Duration(days: 30)),
                          lastDate: Fmt.aujourdhui().add(const Duration(days: 365)),
                        );
                        if (d != null) setS(() => date = d);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: PillButton(
                      label: 'Début ${h(debut)}',
                      variant: PillVariant.clair,
                      onPressed: () async {
                        final t = await showTimePicker(context: ctx, initialTime: debut);
                        if (t != null) setS(() => debut = t);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PillButton(
                      label: 'Fin ${h(fin)}',
                      variant: PillVariant.clair,
                      onPressed: () async {
                        final t = await showTimePicker(context: ctx, initialTime: fin);
                        if (t != null) setS(() => fin = t);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              PillField(libelle: 'Salle', controller: salle),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: Text('Répéter chaque semaine', style: AppText.corps)),
                  RoundIconButton(
                    icone: Icons.remove,
                    taille: 36,
                    couleur: AppColors.puce,
                    onPressed: semaines > 1 ? () => setS(() => semaines--) : null,
                  ),
                  SizedBox(width: 60, child: Text('$semaines sem.', textAlign: TextAlign.center)),
                  RoundIconButton(
                    icone: Icons.add,
                    taille: 36,
                    couleur: AppColors.puce,
                    onPressed: semaines < 30 ? () => setS(() => semaines++) : null,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PillButton(label: 'Créer les séances', onPressed: () => Navigator.pop(ctx, true)),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    await executerAction(
      context,
      () async {
        final n = await ref.read(directorRepositoryProvider).planifierSeances(
              coursId: c.id,
              premiere: date,
              heureDebut: h(debut),
              heureFin: h(fin),
              salle: salle.text,
              semaines: semaines,
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('$n séance(s) créée(s).')));
        }
      },
    );
  }

  Future<void> _nouveauCours(BuildContext context, WidgetRef ref) async {
    final cle = GlobalKey<FormState>();
    final nom = TextEditingController();
    final court = TextEditingController();
    final classe = TextEditingController();
    final salle = TextEditingController();
    String? enseignant;
    final List<Profil> tous = ref.read(comptesProvider).valueOrNull ??
        await ref.read(directorRepositoryProvider).comptes();
    final enseignants = tous.where((p) => p.role == Role.enseignant && p.actif).toList();
    if (!context.mounted) return;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.fond,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Form(
            key: cle,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Nouveau cours', style: AppText.entete),
                  const SizedBox(height: 12),
                  PillField(
                      libelle: 'Intitulé',
                      controller: nom,
                      validator: (v) => validerRequis(v, 'L\'intitulé')),
                  const SizedBox(height: 10),
                  PillField(libelle: 'Nom court', controller: court, indice: 'Flutter'),
                  const SizedBox(height: 10),
                  PillField(
                      libelle: 'Classe',
                      controller: classe,
                      indice: 'DSI 2',
                      validator: validerClasse),
                  const SizedBox(height: 10),
                  PillField(libelle: 'Salle', controller: salle),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(
                        color: AppColors.blanc, borderRadius: BorderRadius.circular(26)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: enseignant,
                        hint: const Text('Enseignant'),
                        items: [
                          for (final e in enseignants)
                            DropdownMenuItem(value: e.id, child: Text(e.nom)),
                        ],
                        onChanged: (v) => setS(() => enseignant = v),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  PillButton(
                    label: 'Créer le cours',
                    onPressed: () {
                      if (cle.currentState!.validate()) Navigator.pop(ctx, true);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final reussi = await executerAction(
      context,
      () => ref.read(directorRepositoryProvider).creerCours(
            nom: nom.text,
            nomCourt: court.text,
            classe: Fmt.normaliserClasse(classe.text),
            salle: salle.text.trim().isEmpty ? null : salle.text.trim(),
            enseignantId: enseignant,
          ),
      succes: 'Cours créé. Planifiez maintenant ses séances.',
    );
    if (reussi) ref.invalidate(coursProvider);
  }
}
