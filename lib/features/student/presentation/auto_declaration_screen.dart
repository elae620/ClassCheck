import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/data/seance_repository.dart';
import 'package:classcheck/core/models/seance.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/student/data/demandes_repository.dart';

/// Séances proposées pour une auto-déclaration : 7 derniers jours et 7 prochains.
final _seancesDeclarablesProvider = FutureProvider.autoDispose<List<Seance>>((ref) {
  final j = Fmt.aujourdhui();
  return ref
      .watch(seanceRepositoryProvider)
      .seancesEntre(j.subtract(const Duration(days: 7)), j.add(const Duration(days: 7)));
});

/// Maquette « E-AutoDeclaration ».
class AutoDeclarationScreen extends ConsumerStatefulWidget {
  const AutoDeclarationScreen({super.key, this.seanceId});
  final String? seanceId;

  @override
  ConsumerState<AutoDeclarationScreen> createState() => _AutoDeclarationScreenState();
}

class _AutoDeclarationScreenState extends ConsumerState<AutoDeclarationScreen> {
  final _form = GlobalKey<FormState>();
  final _motif = TextEditingController();
  String _type = 'retard';
  late String? _seanceId = widget.seanceId;
  bool _envoi = false;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    if (!_form.currentState!.validate()) return;
    if (_seanceId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Choisissez une séance.')));
      return;
    }
    setState(() => _envoi = true);
    final ok = await executerAction(
      context,
      () => ref
          .read(demandesRepositoryProvider)
          .autoDeclarer(seanceId: _seanceId!, type: _type, motif: _motif.text),
      succes: 'Déclaration envoyée à votre enseignant.',
    );
    if (!mounted) return;
    setState(() => _envoi = false);
    if (ok) {
      ref.invalidate(mesAutoDeclarationsProvider);
      _motif.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final seances = ref.watch(_seancesDeclarablesProvider);
    final mesDecl = ref.watch(mesAutoDeclarationsProvider).valueOrNull ?? const [];
    final dejaDeclarees = {for (final d in mesDecl) d.seanceId};
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Auto-déclaration', repli: '/etudiant'),
            Expanded(
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    PillTabs<String>(
                      etirer: true,
                      options: const [
                        ('retard', 'Retard'),
                        ('absence_justifiee', 'Absence justifiée')
                      ],
                      valeur: _type,
                      onChanged: (t) => setState(() => _type = t),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 6),
                      child: Text('Séance', style: AppText.petit),
                    ),
                    AsyncValueView<List<Seance>>(
                      valeur: seances,
                      onReessayer: () => ref.invalidate(_seancesDeclarablesProvider),
                      donnees: (liste) {
                        final choix = liste.where((s) => !dejaDeclarees.contains(s.id)).toList();
                        if (choix.isEmpty) {
                          return const VueVide(message: 'Aucune séance récente à déclarer.');
                        }
                        if (_seanceId != null && !choix.any((s) => s.id == _seanceId)) {
                          _seanceId = null;
                        }
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          decoration: BoxDecoration(
                            color: AppColors.blanc,
                            borderRadius: BorderRadius.circular(26),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _seanceId,
                              hint: Text('Choisir une séance', style: AppText.secondaire),
                              items: [
                                for (final s in choix)
                                  DropdownMenuItem(
                                    value: s.id,
                                    child: Text(
                                        '${Seance.titreCourt(s)} · ${Fmt.heureSql(s.heureDebut)}',
                                        style: AppText.corps),
                                  ),
                              ],
                              onChanged: (v) => setState(() => _seanceId = v),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    PillField(
                      libelle: 'Motif',
                      controller: _motif,
                      lignes: 3,
                      indice: _type == 'retard'
                          ? 'Ex. : problème de transport'
                          : 'Ex. : rendez-vous médical',
                      validator: (v) =>
                          (v ?? '').trim().length < 3 ? 'Le motif est obligatoire' : null,
                    ),
                    const SizedBox(height: 14),
                    AppCard(
                      couleur: AppColors.jaune,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Statut', style: AppText.petit),
                                Text('En attente', style: AppText.sousTitre),
                                Text('Votre enseignant doit valider cette déclaration.',
                                    style: AppText.petit),
                              ],
                            ),
                          ),
                          const Icon(Icons.hourglass_top_rounded),
                        ],
                      ),
                    ),
                    if (mesDecl.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text('Mes déclarations', style: AppText.sousTitre),
                      const SizedBox(height: 8),
                      for (final d in mesDecl.take(5)) ...[
                        AppCard(
                          rayon: 20,
                          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${d.libelleType} · ${Seance.titreCourt(d.seance)}',
                                        style: AppText.sousTitre.copyWith(fontSize: 13)),
                                    Text(d.motif,
                                        style: AppText.petit,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                              StatusPill.demande(d.statut),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: PillButton(label: 'Envoyer', chargement: _envoi, onPressed: _envoyer),
            ),
          ],
        ),
      ),
    );
  }
}
