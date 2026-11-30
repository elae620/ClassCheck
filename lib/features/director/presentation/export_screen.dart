import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:classcheck/core/data/suivi_repository.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/director/domain/export_stats.dart';
import 'package:classcheck/features/director/domain/periode.dart';

/// Maquette « D-Export » : export PDF / CSV.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  Periode _periode = Periode.mois;
  bool _pdf = true;
  bool _envoi = false;

  Future<void> _exporter() async {
    setState(() => _envoi = true);
    await executerAction(context, () async {
      final suivi = ref.read(suiviRepositoryProvider);
      final stats = await suivi.stats(_periode.filtre());
      final risque = await suivi.etudiantsARisque();
      final dossier = await getTemporaryDirectory();
      final horodatage = Fmt.dateSql(DateTime.now());
      final File fichier;
      if (_pdf) {
        fichier = File('${dossier.path}/classcheck_stats_$horodatage.pdf');
        await fichier
            .writeAsBytes(await ExportStats.pdf(stats, periode: _periode.libelle, aRisque: risque));
      } else {
        fichier = File('${dossier.path}/classcheck_stats_$horodatage.csv');
        await fichier.writeAsString(ExportStats.csv(stats, periode: _periode.libelle),
            encoding: utf8);
      }
      await SharePlus.instance.share(ShareParams(
        files: [XFile(fichier.path, mimeType: _pdf ? 'application/pdf' : 'text/csv')],
        subject: 'ClassCheck — statistiques (${_periode.libelle})',
      ));
    });
    if (mounted) setState(() => _envoi = false);
  }

  Widget _format(bool pdf, String titre, String detail, Color couleur) {
    final choisi = _pdf == pdf;
    return AppCard(
      couleur: couleur,
      onTap: () => setState(() => _pdf = pdf),
      bordure: choisi ? Border.all(color: AppColors.texte, width: 1.5) : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre, style: AppText.sousTitre),
                Text(detail, style: AppText.petit),
              ],
            ),
          ),
          StatusPill(
              label: choisi ? 'Choisi' : 'Choisir',
              couleur: choisi ? AppColors.texte : AppColors.blanc,
              couleurTexte: choisi ? AppColors.blanc : AppColors.texte),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Export des statistiques', repli: '/directeur'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text('Période', style: AppText.petit),
                  ),
                  PillTabs<Periode>(
                    etirer: true,
                    options: const [
                      (Periode.semaine, 'Semaine'),
                      (Periode.mois, 'Mois'),
                      (Periode.semestre, 'Semestre'),
                    ],
                    valeur: _periode,
                    onChanged: (p) => setState(() => _periode = p),
                  ),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text('Format', style: AppText.petit),
                  ),
                  _format(true, 'PDF', 'Rapport mis en page, prêt à imprimer', AppColors.lavande),
                  const SizedBox(height: 10),
                  _format(false, 'CSV', 'Données brutes pour Excel', AppColors.menthe),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: PillButton(label: 'Exporter', chargement: _envoi, onPressed: _exporter),
            ),
          ],
        ),
      ),
    );
  }
}
