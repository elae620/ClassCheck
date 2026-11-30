import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:classcheck/core/models/presence.dart';
import 'package:classcheck/core/models/seance.dart';
import 'package:classcheck/core/theme/app_colors.dart';
import 'package:classcheck/core/theme/app_theme.dart';
import 'package:classcheck/core/widgets/widgets.dart';
import 'package:classcheck/features/student/data/demandes_repository.dart';

/// Maquette « E-Reclamation » : nouvelle réclamation avec justificatif.
class NouvelleReclamationScreen extends ConsumerStatefulWidget {
  const NouvelleReclamationScreen({super.key, required this.presence});
  final Presence presence;

  @override
  ConsumerState<NouvelleReclamationScreen> createState() => _NouvelleReclamationScreenState();
}

class _NouvelleReclamationScreenState extends ConsumerState<NouvelleReclamationScreen> {
  final _form = GlobalKey<FormState>();
  final _motif = TextEditingController();
  Uint8List? _photo;
  String _extension = 'jpg';
  bool _envoi = false;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _choisirPhoto(ImageSource source) async {
    final fichier = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
    if (fichier == null) return;
    final octets = await fichier.readAsBytes();
    if (octets.length > 5 * 1024 * 1024) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Fichier trop lourd (5 Mo maximum).')));
      return;
    }
    setState(() {
      _photo = octets;
      _extension = fichier.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
    });
  }

  Future<void> _envoyer() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _envoi = true);
    final ok = await executerAction(
      context,
      () => ref.read(demandesRepositoryProvider).creerReclamation(
            presenceId: widget.presence.id,
            motif: _motif.text,
            justificatif: _photo,
            extension: _extension,
          ),
      succes: 'Réclamation envoyée.',
    );
    if (!mounted) return;
    setState(() => _envoi = false);
    if (ok) {
      ref.invalidate(mesReclamationsProvider);
      context.pushReplacement('/etudiant/reclamations');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.presence.seance;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeader(titre: 'Nouvelle réclamation', repli: '/etudiant/assiduite'),
            Expanded(
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    AppCard(
                      couleur: AppColors.rose,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Absence contestée', style: AppText.petit),
                                Text(Seance.titreCourt(s), style: AppText.sousTitre),
                                if (s != null) Text(s.plage, style: AppText.petit),
                              ],
                            ),
                          ),
                          StatusPill.presence(widget.presence.statut),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    PillField(
                      libelle: 'Motif',
                      controller: _motif,
                      lignes: 4,
                      indice: 'Expliquez la raison de votre absence',
                      validator: (v) => (v ?? '').trim().length < 5 ? 'Décrivez le motif' : null,
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 6),
                      child: Text('Justificatif', style: AppText.petit),
                    ),
                    AppCard(
                      couleur: AppColors.lavande,
                      child: Column(
                        children: [
                          if (_photo != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Image.memory(_photo!, height: 160, fit: BoxFit.cover),
                            )
                          else ...[
                            const Icon(Icons.description_outlined, size: 36),
                            const SizedBox(height: 6),
                            Text('Photo du certificat ou du document', style: AppText.petit),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              PillButton.petit(
                                label: _photo == null ? 'Ajouter une photo' : 'Changer',
                                icone: Icons.photo_camera_outlined,
                                onPressed: () => _choisirPhoto(ImageSource.camera),
                              ),
                              const SizedBox(width: 8),
                              PillButton.petit(
                                label: 'Galerie',
                                variant: PillVariant.clair,
                                icone: Icons.photo_library_outlined,
                                onPressed: () => _choisirPhoto(ImageSource.gallery),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: PillButton(
                label: 'Envoyer la réclamation',
                chargement: _envoi,
                onPressed: _envoyer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
