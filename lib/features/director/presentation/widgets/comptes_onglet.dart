import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/utils/validateurs.dart';
import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/auth/data/auth_repository.dart';
import 'package:classcheck/features/auth/domain/profil.dart';
import 'package:classcheck/features/director/data/director_repository.dart';

/// Onglet « Comptes » de la gestion : activation, rôle, classe, création.
class ComptesOnglet extends ConsumerWidget {
  const ComptesOnglet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comptes = ref.watch(comptesProvider);
    final moi = ref.watch(profilProvider).valueOrNull?.id;
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(comptesProvider),
            child: AsyncValueView<List<Profil>>(
              valeur: comptes,
              onReessayer: () => ref.invalidate(comptesProvider),
              donnees: (liste) {
                // Comptes inactifs (inscriptions à valider) en premier.
                final tri = [...liste]..sort((a, b) => (a.actif ? 1 : 0) - (b.actif ? 1 : 0));
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    for (final p in tri) ...[
                      AppCard(
                        rayon: 22,
                        onTap: p.id == moi ? null : () => _modifier(context, ref, p),
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.nom, style: AppText.sousTitre.copyWith(fontSize: 13)),
                                  Text(
                                      p.sousTitre.isEmpty
                                          ? p.email
                                          : '${p.role.libelle}${p.classe == null ? '' : ' · ${p.classe}'}',
                                      style: AppText.petit),
                                ],
                              ),
                            ),
                            StatusPill(
                              label: p.actif ? 'Actif' : 'Inactif',
                              couleur: p.actif ? AppColors.menthe : AppColors.jaune,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: PillButton(
            label: 'Ajouter un compte',
            icone: Icons.person_add_alt_1_outlined,
            onPressed: () => _ajouter(context, ref),
          ),
        ),
      ],
    );
  }

  Future<void> _modifier(BuildContext context, WidgetRef ref, Profil p) async {
    var role = p.role;
    var actif = p.actif;
    final classe = TextEditingController(text: p.classe ?? '');
    final motif = TextEditingController();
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
              Text(p.nom, style: AppText.entete),
              Text(p.email, style: AppText.petit),
              const SizedBox(height: 14),
              PillTabs<Role>(
                etirer: true,
                options: [for (final r in Role.values) (r, r.libelle)],
                valeur: role,
                onChanged: (r) => setS(() => role = r),
              ),
              if (role == Role.etudiant) ...[
                const SizedBox(height: 12),
                PillField(libelle: 'Classe', controller: classe, indice: 'DSI 2'),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Compte actif', style: AppText.corps),
                value: actif,
                onChanged: (v) => setS(() => actif = v),
              ),
              PillField(libelle: 'Motif (journal d\'audit)', controller: motif),
              const SizedBox(height: 14),
              PillButton(label: 'Enregistrer', onPressed: () => Navigator.pop(ctx, true)),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final reussi = await executerAction(
      context,
      () => ref.read(directorRepositoryProvider).gererCompte(
            p.id,
            role: role,
            classe: role == Role.etudiant ? Fmt.normaliserClasse(classe.text) : null,
            actif: actif,
            motif: motif.text,
          ),
      succes: 'Compte mis à jour.',
    );
    if (reussi) ref.invalidate(comptesProvider);
  }

  Future<void> _ajouter(BuildContext context, WidgetRef ref) async {
    final cle = GlobalKey<FormState>();
    final nom = TextEditingController();
    final email = TextEditingController();
    final classe = TextEditingController();
    final mdp = TextEditingController();
    var role = Role.etudiant;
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
                  Text('Nouveau compte', style: AppText.entete),
                  const SizedBox(height: 12),
                  PillTabs<Role>(
                    etirer: true,
                    options: [for (final r in Role.values) (r, r.libelle)],
                    valeur: role,
                    onChanged: (r) => setS(() => role = r),
                  ),
                  const SizedBox(height: 10),
                  PillField(
                      libelle: 'Nom complet',
                      controller: nom,
                      validator: (v) => validerRequis(v, 'Le nom')),
                  const SizedBox(height: 10),
                  PillField(
                      libelle: 'E-mail',
                      controller: email,
                      clavier: TextInputType.emailAddress,
                      validator: validerEmail),
                  if (role == Role.etudiant) ...[
                    const SizedBox(height: 10),
                    PillField(
                        libelle: 'Classe',
                        controller: classe,
                        indice: 'DSI 2',
                        validator: validerClasse),
                  ],
                  const SizedBox(height: 10),
                  PillField(
                      libelle: 'Mot de passe provisoire',
                      controller: mdp,
                      motDePasse: true,
                      validator: validerMotDePasse),
                  const SizedBox(height: 14),
                  PillButton(
                    label: 'Créer le compte',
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
      () => ref.read(directorRepositoryProvider).creerCompte(
            email: email.text,
            nom: nom.text,
            role: role,
            classe: role == Role.etudiant ? Fmt.normaliserClasse(classe.text) : null,
            motDePasse: mdp.text,
          ),
      succes: 'Compte créé. Communiquez le mot de passe provisoire à son titulaire.',
    );
    if (reussi) ref.invalidate(comptesProvider);
  }
}
