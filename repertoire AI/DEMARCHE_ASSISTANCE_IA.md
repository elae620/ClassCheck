# Répertoire IA — Démarche de réalisation de ClassCheck avec l'assistance d'une IA

Ce document retrace la démarche suivie pour concevoir et réaliser **ClassCheck**, application
mobile de gestion des absences (Flutter + Supabase), avec l'assistance d'un modèle d'IA
générative. Il présente l'organisation en sprints, le partage des rôles entre l'étudiant et
l'IA, les décisions prises à chaque étape, les contrôles qualité, et une sélection de
questions de compréhension posées pour maîtriser le travail produit.

---

## 1. Outil d'assistance utilisé

| Élément | Détail |
|---|---|
| Modèle | **Claude Opus 5.5** (Anthropic), identifiant `claude-opus-5-5` |
| Environnement | Claude Code, application de bureau (onglet Code), connecté au dossier du projet |
| Capacités utilisées | Lecture et écriture du code, exécution de commandes (`flutter analyze`, `flutter test`, `flutter build`, `git`), connecteur Supabase pour inspecter la base, appliquer les migrations SQL et lire les journaux |
| Garde-fous | Validation par l'étudiant des actions sensibles : téléchargement d'un fichier externe, opérations irréversibles sur le dépôt Git, choix fonctionnels |

**Principe directeur :** l'IA a été utilisée comme un **binôme de développement**. Elle
propose, implémente, vérifie et explique. L'étudiant **définit le besoin, arbitre les choix,
valide les livrables et s'approprie le code** par des questions de compréhension. Aucune
production de l'IA n'a été acceptée sans vérification (analyse statique, tests, contrôle sur
la base réelle).

---

## 2. Organisation du projet

### 2.1 Rôles

| Rôle (inspiré de Scrum) | Tenu par | Responsabilités |
|---|---|---|
| Product Owner | Étudiant | Maquettes, cahier des charges, priorités, validation des fonctionnalités |
| Équipe de développement | Étudiant + IA (binôme) | Conception technique, code, base de données, tests |
| Contrôle qualité | Étudiant, outillé par l'IA | Revue du code, tests sur appareil, critères d'acceptation |

### 2.2 Découpage en sprints

| Sprint | Objectif | Livrable principal |
|---|---|---|
| **Sprint 0** — Cadrage et conception | Définir le besoin, le design et l'architecture | Maquettes (35 écrans), design system, modèle de données, cahier des charges structuré |
| **Sprint 1** — Fondations et pointage | Réaliser le cœur du système : comptes, visage, QR dynamique | Flux de pointage complet en 2 étapes |
| **Sprint 2** — Suivi et supervision | Réclamations, auto-déclarations, tableau de bord du directeur | Application fonctionnelle pour les 3 rôles |
| **Sprint 3** — Stabilisation et qualité | Corriger les défauts, renforcer la sécurité et la précision de l'IA | Base sécurisée, reconnaissance faciale fiable, tests |
| **Sprint 4** — Industrialisation | Déploiement, robustesse, architecture, documentation | Code réorganisé, documentation, dépôt prêt à évaluer |

Chaque sprint s'est terminé par une **revue** (le livrable répond-il au besoin ?) et une
**rétrospective** (qu'améliorer dans la manière de travailler ?).

### 2.3 Définition de « terminé »

Une fonctionnalité n'est considérée comme terminée que si :

1. elle respecte la maquette correspondante ;
2. `flutter analyze` ne signale **aucun** avertissement ;
3. les règles métier sont couvertes par des **tests unitaires** qui passent ;
4. les règles côté serveur (droits, refus) sont **testées sur la base réelle** ;
5. aucune clé ni aucun secret n'est présent dans le dépôt ;
6. le changement est commité avec un message explicite.

---

## 3. Déroulement détaillé

### Sprint 0 — Cadrage et conception

**Travail de l'étudiant**
- Conception des **35 maquettes** de l'application pour les trois rôles (étudiant,
  enseignant, directeur), regroupées dans un document unique.
- Extraction du **design system** à partir des maquettes : palette (lavande, violet, menthe,
  jaune, rose, bleu), police Poppins, cartes arrondies, boutons et champs « pilule ».
- Rédaction d'un **cahier des charges sous forme de prompt structuré**, utilisé comme
  référence pendant tout le projet (voir l'annexe A) : rôle attendu, contexte, stack imposée,
  modèle de données, règles métier et de sécurité, liste des écrans, contenu des sprints,
  méthode de travail.

**Choix d'architecture validés**
- Flutter (Material 3) avec Riverpod pour l'état et go_router pour la navigation par rôle.
- Supabase : authentification, PostgreSQL avec **Row Level Security**, temps réel, stockage.
- Architecture **feature-first** (`core` + une fonctionnalité par dossier, en couches
  `data` / `domain` / `presentation`).
- Logique sensible (pointage, décisions) **côté serveur**, dans des fonctions SQL.

**Ce que ce sprint apporte à la démarche :** un prompt précis, appuyé sur des maquettes,
réduit fortement les allers-retours avec l'IA. Le besoin est formulé une fois, de façon
vérifiable, avec des critères de réussite explicites.

### Sprint 1 — Fondations et flux de pointage

**Objectif :** un étudiant absent ne doit pas pouvoir pointer à distance.

**Réalisations**
- Projet Flutter, thème, widgets réutilisables du design system, routeur avec redirections
  selon le rôle et l'état du compte.
- Schéma SQL : 11 tables, RLS sur toutes les tables, journal d'audit alimenté par triggers.
- Authentification, inscription, enregistrement du visage (5 captures).
- **Pointage en deux étapes** :
  1. `scanner_qr` : vérifie un jeton QR renouvelé toutes les 30 s et délivre un ticket de 2 min ;
  2. `valider_pointage` : vérifie le visage et la vivacité, puis enregistre la présence.
- Écrans enseignant : ouverture de séance, QR dynamique, présents en temps réel, clôture
  (les non-pointés passent automatiquement absents).

**Critères d'acceptation (tests 4 à 10 du scénario) :** cas normal, QR expiré, mauvais
visage, photo à la place d'un visage, double pointage, pointage hors fenêtre, séance clôturée.

### Sprint 2 — Suivi, réclamations et supervision

**Réalisations**
- **Étudiant** : auto-déclaration (retard, absence justifiée), réclamation avec photo du
  justificatif (stockage privé), suivi et recours, notifications en temps réel.
- **Enseignant** : validation des auto-déclarations, traitement des réclamations, correction
  manuelle avec **motif obligatoire**, statistiques par cours et par étudiant.
- **Directeur** : tableau de bord filtrable, étudiants à risque, décision finale sur les
  litiges, journal d'audit, règles de l'établissement, gestion des comptes et des emplois du
  temps, export PDF et CSV.
- Côté serveur : fonctions dédiées (`traiter_reclamation`, `corriger_presence`,
  `stats_presences`…) qui vérifient le rôle de l'appelant et tracent chaque décision.

### Sprint 3 — Stabilisation, sécurité et précision de l'IA

Ce sprint a commencé par un **audit complet** du code et de la base de données, avant toute
nouvelle modification. C'est une étape clé de la démarche : on ne construit pas sur une base
non vérifiée.

**Défauts détectés et corrigés**

| Constat | Risque | Correction |
|---|---|---|
| Aucun droit de lecture sur `cours`, `seances`, `regles` pour un utilisateur connecté | Écrans d'accueil vides | Droits ajoutés (migration de correction) |
| Table `presences` sans contrainte d'unicité ni certaines colonnes | Double pointage non bloqué, validation en échec | Colonnes et contrainte `unique (séance, étudiant)` ajoutées |
| Droit `TRUNCATE` accordé aux utilisateurs | Contournement de la RLS | Droit retiré |
| Un étudiant pouvait modifier sa classe | Lecture des données d'une autre classe | Classe réservée au directeur |
| Fonctions internes exposées par l'API | Surface d'attaque inutile | Droits d'exécution retirés |
| Fichier du modèle IA vide | Reconnaissance en « mode démo », non fiable | Modèle MobileFaceNet intégré, après **validation de l'étudiant** et contrôle de ses dimensions |
| Plus aucune séance planifiée | Impossible de tester | Emploi du temps régénéré, clôture automatique des séances oubliées |

**Amélioration de la précision de la reconnaissance faciale**

| Technique | Effet attendu |
|---|---|
| Contrôle de qualité (pose, netteté, éclairage, yeux ouverts) | Ne pas calculer d'empreinte sur une mauvaise photo |
| Alignement du visage sur les yeux | Même cadrage que les images d'entraînement du modèle |
| Moyenne image + miroir | Moins sensible à l'éclairage latéral |
| Vote sur les 5 captures (au moins 2 d'accord) | Éviter qu'une capture ratée laisse passer un sosie |
| Cohérence des 5 captures et unicité du visage | Empêcher l'enregistrement du visage d'un camarade |
| Vivacité à défi aléatoire (clignement ou rotation), limitée à 8 s | Résister à une photo ou une vidéo préparée |

**Vérification :** les scénarios de pointage ont été rejoués **directement sur la base
Supabase** au moyen d'un script de test qui annule toutes ses modifications à la fin. Les
tests 4 à 10, l'isolation des données et le circuit des réclamations se sont comportés comme
attendu.

### Sprint 4 — Industrialisation et mise en production

Ce sprint est né des **retours d'utilisation réelle sur téléphone** remontés par l'étudiant.
Chaque problème a été traité selon la même méthode : **observer → diagnostiquer avec des
preuves (journaux, mesures) → corriger → tester → documenter**.

| Retour de l'étudiant | Diagnostic | Solution |
|---|---|---|
| « Configuration Supabase manquante » au lancement | Lancement sans les paramètres de compilation | Lecture des clés dans un fichier local ignoré par Git, configuration de lancement corrigée |
| Exécution lente | Mesure : 33 s par recompilation ; décodage de la photo sur le fil de l'interface | Cache Gradle (16 s) ; traitement de l'image dans un isolate séparé |
| Inscription bloquée, erreur réseau illisible | Journaux du serveur : aucune requête reçue ; pas de délai maximal côté application | Délai de 20 s sur toutes les requêtes, messages d'erreur clairs ; confirmation d'e-mail à désactiver |
| Changement de projet Supabase | Nouveau projet vide | Script d'installation complet en une seule exécution, vérifié depuis l'API |
| « Ce fichier mélange des éléments sans rapport » (revue de code par l'étudiant) | Plusieurs modèles et écrans par fichier | Refactoring : un modèle, un dépôt ou un écran par fichier ; nouvelle fonctionnalité `reclamations` partagée |

**Documentation produite :** README professionnel (présentation, architecture, sécurité,
installation, tests) et script d'installation de la base.

---

## 4. Assurance qualité

| Indicateur | Résultat final |
|---|---|
| Analyse statique (`flutter analyze`) | 0 avertissement |
| Tests unitaires | 77 tests réussis |
| Tests serveur | Scénarios de pointage, RLS et réclamations validés sur la base réelle |
| Code | 97 fichiers Dart, architecture feature-first, une responsabilité par fichier |
| Base de données | 8 migrations SQL numérotées + script d'installation complet |
| Sécurité | RLS sur toutes les tables, aucune photo stockée, aucune clé dans le dépôt, journal d'audit |

**Ce qui n'a pas pu être vérifié par l'IA** et a été pris en charge par l'étudiant : les
tests sur téléphone réel (caméra, QR entre deux appareils, reconnaissance faciale en
conditions réelles). L'IA l'a signalé explicitement à chaque livraison, au lieu de le
présumer.

---

## 5. Bonnes pratiques appliquées dans l'usage de l'IA

1. **Spécifier avant de générer** : cahier des charges structuré et maquettes comme source de vérité.
2. **Auditer avant de modifier** : état des lieux du code et de la base avant toute correction.
3. **Exiger des preuves** : chaque affirmation de l'IA appuyée par une sortie d'outil
   (analyse, tests, journaux du serveur, requêtes sur la base).
4. **Garder la décision humaine** : téléchargement du modèle, opérations irréversibles sur le dépôt
   et choix fonctionnels soumis à l'accord explicite de l'étudiant.
5. **Protéger les secrets** : clés dans des fichiers ignorés par Git, jamais dans le code.
6. **Petites étapes vérifiables** : un commit par évolution cohérente, avec un message explicite.
7. **S'approprier le code** : questions de compréhension systématiques (section 6), revue
   critique du code par l'étudiant (à l'origine du refactoring final).
8. **Connaître les limites** : ce que l'IA ne peut pas tester est identifié et confié à l'étudiant.

---

## 6. Exemples de questions de compréhension et réponses

Ces questions ont été posées pour comprendre le fonctionnement du système et pouvoir le
défendre. Les réponses sont résumées.

**Q1. Comment le modèle d'IA est-il connecté avec le reste de l'application ?**
> Le modèle tourne **sur le téléphone** et ne fait qu'une chose : transformer un visage en
> 192 nombres (une empreinte). La caméra et ML Kit détectent le visage et vérifient la
> vivacité ; `face_embedding_service.dart` prépare l'image et appelle le modèle ; l'empreinte
> est envoyée à la fonction SQL `valider_pointage`, qui la **compare sur le serveur** aux
> 5 empreintes enregistrées. La photo n'est jamais envoyée, et une application modifiée ne
> peut pas décider seule que le visage est reconnu.

**Q2. Comment fonctionne l'IA de reconnaissance faciale ?**
> Deux modèles travaillent ensemble. ML Kit (Google) trouve le visage, les yeux et l'angle de
> la tête. MobileFaceNet, un réseau de neurones convolutif pré-entraîné, produit une
> empreinte de 192 nombres telle que deux photos d'une même personne sont proches et deux
> personnes différentes éloignées. On mesure la **distance euclidienne** entre empreintes :
> le visage est accepté si la plus petite distance est inférieure au seuil (1,0) et si au
> moins 2 captures sur 5 sont d'accord. Le seuil est un compromis entre sécurité et confort,
> réglable par le directeur.

**Q3. Pourquoi aligner le visage avant de calculer l'empreinte ?**
> Le modèle a appris sur des visages toujours cadrés de la même façon (yeux horizontaux, à
> hauteur fixe). En redressant et en recadrant le visage à partir des yeux, une tête penchée
> ou plus proche de la caméra produit la même image d'entrée, donc une empreinte plus stable.

**Q4. Où se trouvent les fichiers de l'IA ?**
> Le modèle dans `assets/models/mobilefacenet.tflite` ; le code dans `lib/features/face/`
> (`data/` pour la caméra et le modèle, `domain/` pour l'alignement, la qualité, les calculs
> de distance et la vivacité) ; la décision dans les fonctions SQL `valider_pointage` et
> `enregistrer_visage` ; les tests dans `test/face_*_test.dart` et `test/liveness_test.dart`.

**Q5. Qui peut créer une réclamation ?**
> Seul l'**étudiant**, et uniquement pour l'une de ses propres absences. La règle est imposée
> par la base (politique RLS `reclamations_insert`). L'enseignant et le directeur ne créent
> pas de réclamation : ils la traitent (accepter, refuser, transmettre, décision finale), et
> chaque décision est inscrite dans le journal d'audit avec son motif.

**Q6. Comment l'enseignant crée-t-il le QR code de la séance ?**
> Il ouvre la séance du jour en choisissant une fenêtre de pointage, puis l'application
> affiche un QR qui change toutes les 30 secondes. Chaque code est un jeton aléatoire généré
> par le serveur ; une capture d'écran devient donc inutile, et plus aucun code n'est produit
> après la fin de la fenêtre.

**Q7. Comment tester le pointage avec un compte étudiant et un compte enseignant en même temps ?**
> Il faut deux appareils : l'un affiche le QR (l'enseignant, par exemple sur un émulateur),
> l'autre le scanne (l'étudiant, sur un vrai téléphone pour les caméras). La commande
> `flutter run -d all` lance l'application sur les deux. Les cas d'erreur (QR expiré, mauvais
> visage, double pointage…) se testent en suivant le scénario de test.

**Q8. L'inscription reste bloquée puis affiche une erreur réseau : pourquoi ?**
> Les journaux du serveur montraient qu'aucune requête n'était arrivée : la connexion du
> téléphone n'aboutissait pas. Côté application, aucun délai maximal n'était défini, d'où
> l'attente d'environ 2 minutes. Correction : délai de 20 secondes et message clair. Un second
> problème a été identifié au passage : la confirmation par e-mail, à désactiver pour des
> adresses de test.

**Q9. Donne-moi la structure des fichiers et le rôle de chaque fichier.**
> L'application suit une architecture **feature-first** :
>
> | Dossier | Rôle | Exemples |
> |---|---|---|
> | `lib/main.dart` | Démarrage : configuration, Supabase, routeur | — |
> | `lib/core/config`, `core/supabase` | Lecture des clés, client Supabase, session chiffrée, délai réseau | `env.dart`, `timeout_client.dart` |
> | `lib/core/router` | Routes et contrôle d'accès selon le rôle | `app_router.dart` |
> | `lib/core/models` | Un modèle de données par fichier | `seance.dart`, `presence.dart`, `reclamation.dart`, `statistiques.dart` |
> | `lib/core/data` | Accès aux données partagé par plusieurs rôles | `seance_repository.dart`, `suivi_repository.dart`, `justificatifs_storage.dart` |
> | `lib/core/widgets`, `core/theme` | Design system des maquettes | `pill_button.dart`, `status_pill.dart`, `app_colors.dart` |
> | `lib/features/<fonctionnalité>/data` | Dépôts : appels aux tables et aux fonctions SQL | `student_repository.dart`, `teacher_repository.dart` |
> | `lib/features/<fonctionnalité>/domain` | Règles métier pures, testées unitairement | `face_alignment.dart`, `liveness.dart`, `assiduite.dart`, `periode.dart` |
> | `lib/features/<fonctionnalité>/presentation` | Un écran par fichier | `scan_screen.dart`, `qr_seance_screen.dart`, `audit_screen.dart` |
> | `assets/models` | Modèle d'IA MobileFaceNet | `mobilefacenet.tflite` |
> | `supabase/migrations` | Schéma, sécurité (RLS), fonctions et triggers SQL | `001_tables.sql` à `008_seed_sprint2.sql` |
> | `test/` | Tests unitaires | `face_precision_test.dart`, `suivi_test.dart` |
>
> Les fonctionnalités sont `auth` (comptes), `face` (reconnaissance faciale), `student`,
> `teacher`, `reclamations` (traitement partagé enseignant / direction) et `director`. Chaque
> fichier a une seule responsabilité, ce qui permet de retrouver rapidement le code d'un
> écran ou d'une règle.

**Q10. (Revue de code) Ce fichier de modèles contient des parties sans relation : faut-il le séparer ?**
> Oui. L'analyse a montré le même défaut dans plusieurs fichiers d'écrans et de dépôts. Le
> code a été réorganisé selon le **principe de responsabilité unique** : un modèle, un dépôt
> ou un écran par fichier, avec des noms explicites. Le comportement est resté identique,
> vérifié par l'analyse statique, les tests (77) et la compilation de l'application.

**Q11. Donne-moi un scénario d'exécution avec les fichiers appelés à chaque étape et leur rôle à ce moment.**
> Chaque action suit le même chemin : **écran** (`presentation/`) → **provider** Riverpod →
> **dépôt** (`data/`) → **Supabase** (table protégée par la RLS ou fonction SQL), avec les
> triggers d'audit. Exemple sur le cœur du système, le pointage :
>
> | Étape | Fichiers appelés, dans l'ordre | Rôle à ce moment |
> |---|---|---|
> | 1. Lancement | `main.dart` → `env.dart` → `app_router.dart` | Lire la configuration, initialiser Supabase, choisir l'écran selon la connexion et le rôle |
> | 2. Ouverture de séance | `ouvrir_seance_screen.dart` → `teacher_repository.dart` → `ouvrir_seance` (SQL) | L'enseignant fixe la fenêtre de pointage ; le serveur vérifie ses droits et ouvre la séance |
> | 3. QR dynamique | `qr_seance_screen.dart` → `teacher_repository.genererQr()` → `generer_qr` (SQL) → `qr_seance.dart` | Un jeton aléatoire valable 30 s est créé et affiché sous forme de QR, renouvelé automatiquement |
> | 4. Scan | `scan_screen.dart` → `QrPayload.decoder()` → `student_repository.scannerQr()` → `scanner_qr` (SQL) → `pointage.dart` | Le QR est lu et vérifié (séance ouverte, fenêtre, jeton valide, pas de double pointage) ; un ticket de 2 min est délivré |
> | 5. Vivacité | `selfie_screen.dart` → `face_camera.dart` → `liveness.dart` | ML Kit suit le visage ; le défi aléatoire (clignement ou rotation) prouve qu'il est vivant |
> | 6. Empreinte | `face_repository.dart` → `face_embedding_service.dart` → `face_quality.dart`, `face_alignment.dart` | La photo est contrôlée, alignée, transformée en 192 nombres par MobileFaceNet, puis supprimée |
> | 7. Décision | `student_repository.validerPointage()` → `valider_pointage` (SQL) | Le serveur compare l'empreinte aux 5 captures (seuil et vote), enregistre la présence et l'audit |
> | 8. Résultat | `pointage_resultat_screen.dart` → `messages_erreur.dart` | Affiche « Présence validée » ou la raison précise du refus |
> | 9. Suivi en direct | `presents_screen.dart` → `teacher_repository.presencesEnDirect()` | La présence apparaît en temps réel chez l'enseignant |
> | 10. Clôture | `cloture_action.dart` → `cloturer_seance` (SQL) → `cloture_screen.dart` | Les non-pointés passent absents, puis le bilan s'affiche |
>
> Le même principe s'applique aux autres parcours : une réclamation passe par
> `nouvelle_reclamation_screen.dart` → `demandes_repository.dart` →
> `justificatifs_storage.dart`, puis par `reclamation_detail_screen.dart` →
> `suivi_repository.dart` → `traiter_reclamation` (SQL).

---

## 7. Bilan et retour d'expérience

**Apports de l'assistance IA**
- Accélération de l'implémentation, notamment pour le SQL de sécurité (RLS, fonctions,
  triggers) et la chaîne de traitement d'image.
- Diagnostic outillé : lecture des journaux du serveur, requêtes sur la base, mesures de
  performance.
- Explications à la demande, qui ont permis de comprendre et de pouvoir défendre chaque
  partie du système.

**Points de vigilance retenus**
- Le code généré doit être **audité** : la revue de début de Sprint 3 a révélé des défauts
  réels (droits manquants, modèle absent, contraintes manquantes).
- Les affirmations doivent être **vérifiées par des preuves** : tests, journaux, mesures.
- Les tests sur matériel réel restent indispensables et ne peuvent pas être délégués à l'IA.
- La responsabilité des choix (sécurité, données, fonctionnalités) reste **humaine**.

**Compétences développées :** formulation d'un besoin vérifiable, conduite d'un projet par
sprints, revue critique de code, sécurité des données (RLS, secrets), compréhension d'une
chaîne de reconnaissance faciale, tests et documentation.

---

## Annexe A — Structure du cahier des charges (prompt de cadrage)

Le prompt initial, rédigé à partir des maquettes, était organisé en sections :

| Section | Contenu |
|---|---|
| Rôle | Développeur Flutter senior spécialisé Supabase, sécurité (RLS) et ML embarqué |
| Contexte | Dossier du projet, IDE, cible Android, backend Supabase, maquettes comme source de vérité, interface en français |
| Sujet | Trois rôles ; innovation : QR dynamique (30 s) + vérification faciale avec vivacité ; traçabilité complète |
| Stack imposée | Flutter, Riverpod, go_router, supabase_flutter, camera, ML Kit, TFLite, mobile_scanner, qr_flutter… ; clés jamais dans le code |
| Design system | Couleurs, police, formes, widgets réutilisables à créer en premier |
| Modèle de données | 11 tables, migrations SQL numérotées |
| Règles métier et sécurité | RLS, pointage en 2 étapes par fonctions SQL, empreintes faciales, clôture automatique, audit avec motif obligatoire |
| Écrans | Liste des 35 écrans par rôle |
| Sprint 1 / Sprint 2 | Contenu et critères de réussite de chaque sprint |
| Méthode | Lire les maquettes, planifier, petites étapes vérifiables (`flutter analyze`, tests), signaler les écarts, README final |

## Annexe B — Traçabilité dans le dépôt

| Élément | Emplacement |
|---|---|
| Historique des évolutions | Messages de commit Git, un commit par évolution cohérente |
| Schéma et règles de la base | `supabase/migrations/` (001 à 008) |
| Tests serveur rejouables | `supabase/tests/30_scenarios_supabase.sql` |
| Tests unitaires | `test/` |
| Documentation technique | `README.md` |
