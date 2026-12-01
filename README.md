<div align="center">

# ClassCheck

**Gestion des absences par QR code dynamique et reconnaissance faciale**

Application mobile Flutter + Supabase pour un établissement scolaire :
étudiants, enseignants et direction sur une seule plateforme, avec un pointage
impossible à faire à distance et un suivi entièrement traçable.

![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Postgres%20%7C%20Auth%20%7C%20Realtime%20%7C%20Storage-3FCF8E?logo=supabase&logoColor=white)
![Android](https://img.shields.io/badge/Plateforme-Android-3DDC84?logo=android&logoColor=white)
![Tests](https://img.shields.io/badge/tests-70%20r%C3%A9ussis-brightgreen)

</div>

---

> **Démarche de réalisation et usage de l'IA :** voir le
> [répertoire IA](repertoire%20AI/DEMARCHE_ASSISTANCE_IA.md) (sprints, méthode, questions de compréhension).

## Sommaire

1. [Présentation](#présentation)
2. [Fonctionnalités](#fonctionnalités)
3. [Le pointage sécurisé](#le-pointage-sécurisé)
4. [Architecture technique](#architecture-technique)
5. [Modèle de données](#modèle-de-données)
6. [Sécurité et vie privée](#sécurité-et-vie-privée)
7. [Installation](#installation)
8. [Comptes de démonstration](#comptes-de-démonstration)
9. [Tests](#tests)
10. [Structure du projet](#structure-du-projet)
11. [Limites et perspectives](#limites-et-perspectives)

---

## Présentation

Dans la plupart des établissements, l'appel se fait sur papier ou par une simple liste
cochée : il prend du temps, se prête aux fraudes (un camarade signe à la place d'un absent)
et rend le suivi des absences difficile.

**ClassCheck** remplace l'appel par un pointage en deux étapes, fait par l'étudiant
lui-même depuis son téléphone :

1. il scanne un **QR code projeté en classe, renouvelé toutes les 30 secondes** ;
2. il confirme son identité par un **selfie avec test de vivacité**, comparé à son visage
   enregistré.

Un étudiant absent ne peut donc pas pointer à distance : il lui faudrait le code affiché en
salle au même instant **et** son propre visage, vivant, devant la caméra. Chaque action
(pointage, refus, correction, décision) est inscrite dans un **journal d'audit**.

L'application couvre ensuite tout le cycle de suivi : auto-déclarations de retard,
réclamations avec justificatif, statistiques, détection des étudiants à risque, décisions de
la direction et export des rapports.

## Fonctionnalités

### Étudiant
- Inscription, enregistrement du visage (5 captures guidées, aucune photo conservée)
- Séances du jour et emploi du temps (vue jour / semaine)
- **Pointage** : scan du QR, test de vivacité, selfie, résultat détaillé (validé / refusé et pourquoi)
- Assiduité : taux de présence, progression mensuelle, historique filtrable par cours
- Auto-déclaration d'un retard ou d'une absence justifiée
- Réclamation sur une absence avec photo du justificatif, suivi du traitement, recours auprès de la direction
- Notifications en temps réel : seuil d'absences proche, décisions sur ses demandes

### Enseignant
- Séances du jour, ouverture d'une séance avec une fenêtre de pointage (5 à 20 min)
- **QR dynamique** projeté en classe et liste des présents en direct
- Clôture de la séance : les étudiants non pointés passent automatiquement absents
- Correction manuelle d'une présence avec motif obligatoire
- Validation des auto-déclarations, traitement des réclamations (accepter, refuser, transmettre)
- Statistiques par cours et par étudiant

### Direction
- Tableau de bord : taux de présence, absences par classe, filtres période / classe / matière
- Étudiants à risque (proches du seuil d'exclusion ou au-delà)
- Décision finale sur les réclamations en litige
- Journal d'audit filtrable (corrections, décisions)
- Règles de l'établissement : seuil d'exclusion, fenêtre de pointage, durée du QR, exigence du visage, sensibilité de la reconnaissance
- Gestion des comptes (activation, rôle, classe, création) et des emplois du temps
- Export des statistiques en **PDF** (rapport) ou **CSV** (Excel)

## Le pointage sécurisé

```mermaid
sequenceDiagram
    autonumber
    actor Ens as Enseignant
    actor Etu as Étudiant
    participant App as Application (téléphone)
    participant DB as Supabase

    Ens->>DB: ouvrir_seance (fenêtre de pointage)
    loop toutes les 30 s
        Ens->>DB: generer_qr
        DB-->>Ens: jeton aléatoire (128 bits)
    end
    Etu->>App: scan du QR affiché en classe
    App->>DB: scanner_qr(séance, jeton)
    DB-->>App: ticket valable 2 min
    Etu->>App: geste de vivacité + selfie
    App->>App: détection, alignement, empreinte du visage (192 nombres)
    App->>DB: valider_pointage(ticket, empreinte, vivacité)
    DB->>DB: comparaison aux 5 captures de référence
    DB-->>App: présence validée ou refus motivé
    DB-->>Ens: présent affiché en temps réel
```

| Contrôle | Où | Ce qu'il empêche |
|---|---|---|
| QR renouvelé toutes les 30 s | Serveur | Partager une capture d'écran du code |
| Fenêtre de pointage | Serveur | Pointer en fin de cours ou après |
| Ticket de 2 min, à usage unique, 3 essais | Serveur | Rejouer ou forcer une validation |
| Une présence par étudiant et par séance | Base (contrainte d'unicité) | Le double pointage |
| Test de vivacité tiré au hasard (clignement ou rotation de la tête) | Téléphone | Présenter une photo ou une vidéo |
| Comparaison du visage | **Serveur** | Une application modifiée qui répondrait « c'est bien moi » |
| Visage unique par compte | Serveur | Enregistrer le visage d'un camarade |

### Reconnaissance faciale

Le modèle **MobileFaceNet** (TensorFlow Lite, exécuté sur le téléphone) transforme un visage
en une empreinte de 192 nombres. La chaîne de traitement :

1. **Détection** (Google ML Kit) : visage, yeux, orientation de la tête ;
2. **Contrôle de qualité** : visage de face, assez grand, net, bien éclairé, yeux ouverts ;
3. **Alignement** sur les yeux : le visage est recadré en 112 × 112 comme les images
   d'entraînement du modèle ;
4. **Empreinte** : moyenne de l'image et de son miroir, normalisée ;
5. **Décision côté serveur** : distance euclidienne aux 5 captures de référence ; le visage
   est accepté si la plus petite distance est sous le seuil (1,0 par défaut) **et** si au
   moins 2 captures sur 5 le reconnaissent.

Le seuil et le nombre de captures requises sont réglables par la direction.

## Architecture technique

```mermaid
flowchart LR
    subgraph Mobile["Application Flutter"]
        UI["Écrans<br/>(Material 3)"] --> State["Riverpod<br/>(état)"]
        State --> Repo["Dépôts de données"]
        UI --> Nav["go_router<br/>(accès par rôle)"]
        Repo --> ML["ML Kit + TFLite<br/>(visage, sur l'appareil)"]
    end
    subgraph Cloud["Supabase"]
        Auth["Auth"]
        PG["PostgreSQL<br/>RLS · fonctions RPC · triggers d'audit"]
        RT["Realtime"]
        ST["Storage<br/>(justificatifs)"]
    end
    Repo --> Auth
    Repo --> PG
    Repo --> RT
    Repo --> ST
```

| Domaine | Choix |
|---|---|
| Interface | Flutter, Dart (null-safety), Material 3, police Poppins |
| État / navigation | `flutter_riverpod`, `go_router` (redirections selon la connexion et le rôle) |
| Backend | Supabase : Auth, PostgreSQL, Realtime, Storage |
| Logique métier sensible | Fonctions SQL (`security definer`) appelées en RPC |
| Vision | `camera`, `google_mlkit_face_detection`, `tflite_flutter` (MobileFaceNet) |
| QR | `qr_flutter` (affichage), `mobile_scanner` (lecture) |
| Export | `pdf`, `share_plus` |
| Session | `flutter_secure_storage` (session chiffrée par le Keystore Android) |

L'architecture est **feature-first** : `lib/core` regroupe le code partagé (thème, routeur,
modèles, widgets du design system) et chaque fonctionnalité (`auth`, `face`, `student`,
`teacher`, `reclamations`, `director`) est découpée en couches `data` (accès aux données),
`domain` (modèles et règles métier testables) et `presentation` (écrans). Chaque fichier a une
seule responsabilité : un modèle, un dépôt ou un écran.

## Modèle de données

| Table | Contenu |
|---|---|
| `profils` | Utilisateur (nom, rôle, classe, empreintes du visage, actif) |
| `cours`, `seances` | Cours d'une classe et leurs séances (horaires, statut, fenêtre de pointage) |
| `presences` | Statut par étudiant et par séance : présent, retard ou absent, méthode, absence justifiée |
| `qr_tokens`, `tickets_pointage` | Jetons QR (30 s) et tickets de validation (2 min) |
| `auto_declarations` | Retards et absences déclarés par l'étudiant |
| `reclamations` | Contestations d'absence : statut, justificatif, avis de l'enseignant, décision |
| `notifications` | Alertes adressées aux utilisateurs |
| `regles` | Paramètres de l'établissement |
| `audit_log` | Journal de toutes les actions sensibles, avec le motif |

Le schéma complet se trouve dans [`supabase/migrations/`](supabase/migrations).

## Sécurité et vie privée

- **Row Level Security** sur toutes les tables : un étudiant ne voit que ses propres
  données, un enseignant ses cours, la direction l'ensemble.
- **Aucune photo n'est stockée ni envoyée** : seules les empreintes numériques quittent le
  téléphone, et la colonne qui les contient n'est lisible par personne via l'API.
- Les écritures sensibles (présences, QR, décisions) passent **uniquement** par des fonctions
  SQL qui vérifient le rôle de l'appelant.
- **Motif obligatoire** pour toute correction ou décision, conservé dans le journal d'audit.
- Les comptes enseignant et directeur créés depuis l'application restent **inactifs** jusqu'à
  leur validation par la direction.
- Les justificatifs sont dans un espace de stockage **privé**, accessible seulement à
  l'étudiant, à l'enseignant du cours et à la direction.
- Aucune clé n'est écrite dans le code source ni versionnée.

## Installation

### Prérequis

- Flutter 3.47 (stable) ou plus récent, avec le SDK Android ; JDK 17
- Android Studio, et un téléphone Android 8.0 ou plus (API 26)
- Un projet [Supabase](https://supabase.com)

### 1. Base de données

Dans le tableau de bord Supabase :

1. **SQL Editor → New query** : coller le contenu de
   [`supabase/setup_complet.sql`](supabase/setup_complet.sql), puis **Run**.
   Ce script crée les tables, la sécurité, les fonctions, l'espace de stockage et des
   données de démonstration. Les migrations individuelles se trouvent dans
   `supabase/migrations/` (à exécuter dans l'ordre 001 → 008).
2. **Authentication → Sign In / Providers → Email** : désactiver **Confirm email**.

### 2. Configuration de l'application

Copier le modèle de configuration et y renseigner l'URL du projet et sa clé *publishable*
(Supabase → Project Settings → API) :

```bash
copy dart_defines.example.json dart_defines.json
copy dart_defines.json assets\config\supabase.json
```

```json
{
  "SUPABASE_URL": "https://<votre-projet>.supabase.co",
  "SUPABASE_ANON_KEY": "sb_publishable_..."
}
```

Ces deux fichiers sont ignorés par git.

### 3. Lancement

```bash
flutter pub get
flutter run --dart-define-from-file=dart_defines.json
```

Depuis Android Studio, la configuration **ClassCheck (rapide, release)** lance une version
optimisée, recommandée pour tester la caméra et la reconnaissance faciale.

Pour générer l'application installable :

```bash
flutter build apk --release --dart-define-from-file=dart_defines.json
```

## Comptes de démonstration

Créés par le script d'installation. Mot de passe commun : `Test1234!`

| Rôle | E-mail | Contexte |
|---|---|---|
| Direction | `directeur@ecole.tn` | Accès complet |
| Enseignant | `karim@ecole.tn` | Flutter (DSI 2), du lundi au samedi à 10:00 |
| Enseignante | `salma@ecole.tn` | Réseaux (lun/mer 08:30), Bases de données avancées (mar/jeu 14:00) |
| Étudiant | `ali@ecole.tn` | DSI 2 |
| Étudiante | `sara@ecole.tn` | DSI 2, une réclamation en attente |
| Étudiant | `omar@ecole.tn` | DSI 2, nombreuses absences (étudiant à risque) |

Pour tester le pointage, il faut deux appareils : l'un affiche le QR (enseignant), l'autre le
scanne (étudiant). À la première connexion, chaque étudiant enregistre son visage.

## Tests

```bash
flutter analyze   # aucun avertissement
flutter test      # 70 tests unitaires
```

| Fichier | Périmètre |
|---|---|
| `face_math_test.dart`, `face_precision_test.dart` | Distance entre visages, vote sur les captures, alignement, contrôles de qualité |
| `liveness_test.dart` | Vivacité : clignement, rotation, photo fixe refusée, expiration |
| `qr_token_test.dart` | Validité du jeton (30 s), décodage du QR |
| `suivi_test.dart` | Statistiques, étudiants à risque, export CSV / PDF, réclamations, audit |
| `reseau_test.dart`, `env_test.dart` | Délai réseau, messages d'erreur, configuration |

Les règles métier du serveur se testent directement dans Supabase : le script
[`supabase/tests/30_scenarios_supabase.sql`](supabase/tests/30_scenarios_supabase.sql) rejoue
les scénarios de pointage (cas normal, QR expiré, mauvais visage, photo, double pointage,
hors fenêtre, séance clôturée), l'isolation des données et le circuit des réclamations,
puis **annule toutes ses modifications**.

## Structure du projet

```
lib/
├── main.dart                 Démarrage (configuration, Supabase, routeur)
├── core/                     Code partagé
│   ├── config/               Lecture de la configuration
│   ├── data/                 Séances, suivi (réclamations, statistiques), justificatifs
│   ├── models/               Un modèle par fichier : séance, présence, cours, règles,
│   │                         réclamation, auto-déclaration, notification, audit, statistiques
│   ├── router/               Routes et contrôle d'accès par rôle
│   ├── supabase/             Client, session sécurisée, délai réseau
│   ├── theme/                Couleurs et typographie des maquettes
│   ├── utils/                Formatage, validations, messages d'erreur
│   └── widgets/              Design system (cartes, boutons pilule, statistiques…)
└── features/
    ├── auth/                 Accueil, connexion, inscription, profil
    ├── face/                 Caméra, IA de reconnaissance, vivacité, enregistrement
    ├── student/              Accueil, scan, selfie, assiduité, auto-déclaration, réclamations
    ├── teacher/              Séance, QR, présents, clôture, correction, statistiques
    ├── reclamations/         Traitement des réclamations (enseignant et direction)
    └── director/             Tableau de bord, risque, audit, règles, gestion, export
assets/models/                Modèle MobileFaceNet (.tflite)
supabase/
├── migrations/               Schéma SQL numéroté (001 → 008)
├── setup_complet.sql         Installation en une seule fois
└── tests/                    Scénarios SQL
test/                         Tests unitaires
```

## Limites et perspectives

- **Plateforme** : l'application cible Android ; une version iOS demanderait la configuration
  des permissions caméra et une validation sur appareil.
- **Seuil de reconnaissance** : la valeur par défaut (1,0) convient en général ; elle peut être
  ajustée par la direction à partir des distances enregistrées dans le journal d'audit.
- **Notifications** : elles sont affichées dans l'application en temps réel ; l'envoi de
  notifications push (Firebase Cloud Messaging) est une évolution possible.
- **Clôture automatique** : les séances oubliées sont clôturées à l'ouverture de l'application
  par un enseignant ou la direction ; une tâche planifiée côté serveur (`pg_cron`) rendrait ce
  traitement indépendant de l'application.

---

<div align="center">
Mini-projet — module Développement cross-platform · DSI31
</div>
