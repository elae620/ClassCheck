import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:classcheck/core/models/notification_app.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/utils/formatters.dart';
import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/student/data/demandes_repository.dart';

/// Maquette « E-Notifications ».
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // Ouvrir l'écran marque tout comme lu (la liste reste affichée).
    Future.microtask(() => ref.read(demandesRepositoryProvider).toutMarquerLu().catchError((_) {}));
  }

  @override
  Widget build(BuildContext context) {
    final notifs = ref.watch(notificationsProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Notifications', repli: '/etudiant'),
            Expanded(
              child: AsyncValueView<List<NotificationApp>>(
                valeur: notifs,
                onReessayer: () => ref.invalidate(notificationsProvider),
                donnees: (liste) {
                  final tri = [...liste]..sort((a, b) => b.creeA.compareTo(a.creeA));
                  if (tri.isEmpty) {
                    return const VueVide(
                        message: 'Aucune notification.', icone: Icons.notifications_none_rounded);
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    children: [
                      for (final n in tri) ...[
                        AppCard(
                          rayon: 22,
                          couleur: _couleur(n),
                          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(_icone(n), size: 22),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(n.titre, style: AppText.sousTitre.copyWith(fontSize: 13)),
                                    Text(n.message, style: AppText.petit),
                                    const SizedBox(height: 4),
                                    Text('${Fmt.jourCourt(n.creeA)} · ${Fmt.heure(n.creeA)}',
                                        style: AppText.petit.copyWith(fontSize: 10)),
                                  ],
                                ),
                              ),
                              if (!n.lu)
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                      color: AppColors.bleu, shape: BoxShape.circle),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _couleur(NotificationApp n) => switch (n.type) {
        'seuil' => AppColors.jaune,
        'reclamation' when n.titre.contains('acceptée') => AppColors.menthe,
        'reclamation' when n.titre.contains('refusée') => AppColors.rose,
        'reclamation' => AppColors.lavande,
        _ => AppColors.blanc,
      };

  static IconData _icone(NotificationApp n) => switch (n.type) {
        'seuil' => Icons.warning_amber_rounded,
        'reclamation' => Icons.mark_email_read_outlined,
        'auto_declaration' => Icons.how_to_reg_outlined,
        _ => Icons.notifications_none_rounded,
      };
}
