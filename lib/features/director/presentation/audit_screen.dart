import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/models/entree_audit.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/auth/domain/profil.dart';
import 'package:classcheck/features/director/data/director_repository.dart';

enum _FiltreAudit { tout, corrections, decisions }

/// Maquette « D-Audit » : journal d'audit.
class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({super.key});

  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<AuditScreen> {
  _FiltreAudit _filtre = _FiltreAudit.tout;

  String _quand(DateTime d) {
    final aujourdhui = Fmt.aujourdhui();
    if (Fmt.memeJour(d, aujourdhui)) return Fmt.heure(d);
    if (Fmt.memeJour(d, aujourdhui.subtract(const Duration(days: 1)))) return 'Hier';
    return Fmt.jourCourt(d);
  }

  String _detail(EntreeAudit e, Map<String, String> noms) {
    final d = e.details;
    String nom(Object? id) => Fmt.nomCourt(noms[id] ?? 'étudiant');
    String statut(Object? s) => switch (s) {
          'present' => 'Présent',
          'absent' => 'Absent',
          'retard' => 'Retard',
          'acceptee' => 'Acceptée',
          'refusee' => 'Refusée',
          'transmise' => 'Transmise',
          'validee' => 'Validée',
          'en_attente' => 'En attente',
          null => '—',
          _ => '$s',
        };
    final parties = <String>[e.acteurNom ?? 'Système'];
    if (d['etudiant_id'] != null) parties.add(nom(d['etudiant_id']));
    if (d.containsKey('nouveau')) {
      parties.add('${statut(d['ancien'])} vers ${statut(d['nouveau'])}');
    }
    if (d['erreur'] != null) parties.add('${d['erreur']}');
    if (d['distance'] != null) parties.add('distance ${d['distance']}');
    final motif = e.motif == null ? '' : ' · Motif : ${e.motif}';
    return parties.join(' · ') + motif;
  }

  @override
  Widget build(BuildContext context) {
    final audit = ref.watch(auditProvider);
    final noms = {
      for (final p in ref.watch(comptesProvider).valueOrNull ?? const <Profil>[]) p.id: p.nom
    };
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Journal d\'audit', repli: '/directeur'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: PillTabs<_FiltreAudit>(
                options: const [
                  (_FiltreAudit.tout, 'Tout'),
                  (_FiltreAudit.corrections, 'Corrections'),
                  (_FiltreAudit.decisions, 'Décisions'),
                ],
                valeur: _filtre,
                onChanged: (f) => setState(() => _filtre = f),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(auditProvider),
                child: AsyncValueView<List<EntreeAudit>>(
                  valeur: audit,
                  onReessayer: () => ref.invalidate(auditProvider),
                  donnees: (toutes) {
                    final l = toutes
                        .where((e) => switch (_filtre) {
                              _FiltreAudit.tout => true,
                              _FiltreAudit.corrections => e.estCorrection,
                              _FiltreAudit.decisions => e.estDecision,
                            })
                        .toList();
                    if (l.isEmpty) {
                      return ListView(children: const [VueVide(message: 'Aucune entrée.')]);
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: l.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final e = l[i];
                        return AppCard(
                          rayon: 20,
                          couleur: e.estCorrection
                              ? AppColors.jaune
                              : (e.estDecision ? AppColors.lavande : AppColors.blanc),
                          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(e.libelle,
                                        style: AppText.sousTitre.copyWith(fontSize: 13)),
                                  ),
                                  Text(_quand(e.creeA), style: AppText.petit),
                                ],
                              ),
                              Text(_detail(e, noms), style: AppText.petit),
                            ],
                          ),
                        );
                      },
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
