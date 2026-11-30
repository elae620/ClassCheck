import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/director/presentation/widgets/comptes_onglet.dart';
import 'package:classcheck/features/director/presentation/widgets/emplois_du_temps_onglet.dart';

/// Maquette « D-Gestion » : comptes et emplois du temps.
class GestionScreen extends ConsumerStatefulWidget {
  const GestionScreen({super.key});

  @override
  ConsumerState<GestionScreen> createState() => _GestionScreenState();
}

class _GestionScreenState extends ConsumerState<GestionScreen> {
  bool _emplois = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Gestion', repli: '/directeur'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: PillTabs<bool>(
                etirer: true,
                options: const [(false, 'Comptes'), (true, 'Emplois du temps')],
                valeur: _emplois,
                onChanged: (v) => setState(() => _emplois = v),
              ),
            ),
            Expanded(child: _emplois ? const EmploisDuTempsOnglet() : const ComptesOnglet()),
          ],
        ),
      ),
    );
  }
}
