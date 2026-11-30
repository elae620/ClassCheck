import 'package:classcheck/core/models/statistiques.dart';
import 'package:classcheck/core/utils/formatters.dart';

/// Période d'analyse du tableau de bord et de l'export.
enum Periode {
  semaine('Semaine', 7),
  mois('Mois', 30),
  semestre('Semestre', 182),
  tout('Tout', 0);

  const Periode(this.libelle, this.jours);
  final String libelle;
  final int jours;

  FiltreStats filtre({String? classe, String? coursId}) => FiltreStats(
        debut: jours == 0 ? null : Fmt.aujourdhui().subtract(Duration(days: jours)),
        fin: jours == 0 ? null : Fmt.aujourdhui(),
        classe: classe,
        coursId: coursId,
      );
}
