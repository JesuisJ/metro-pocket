# Métro Pocket — Présentation du projet (français)

> **État au 12/12/2026 : DEMO fonctionnelle.** Cinq applications natives tournent avec des horaires fictifs. Les données réelles d’Île-de-France Mobilités (API PRIM) ne sont **pas encore connectées** : aucune requête réelle n’a été faite. Chaque écran affiche un badge DEMO.

Métro Pocket est une application compagnon rétro, sur écran LCD vert, pour Paris et l’Île-de-France. Elle répond à une seule question en fin de soirée : **« Combien de temps me reste-t-il avant de partir pour attraper le dernier trajet ? »** Un petit monstre en pixels original, *Mochi*, change d’humeur à mesure que le temps passe.

| macOS | Windows |
|---|---|
| <img src="../../apps/macos/snapshots/app-tour/04-home-fr-main.png" alt="Application macOS, écran d’accueil (données DEMO)" width="420"> | <img src="../review/windows/screenshots/home-fr-regular.png" alt="Application Windows, écran d’accueil (données DEMO)" width="420"> |

| iOS | Android | Linux |
|---|---|---|
| <img src="../../apps/ios/screenshots/uitest/01-home-fr.png" alt="Application iOS, accueil" width="190"> | <img src="../evidence/android/home-fr.png" alt="Application Android, accueil" width="190"> | <img src="../evidence/linux/mvp-regular-home-fr.png" alt="Application Linux, accueil" width="320"> |

Toutes les captures proviennent des vraies applications (Mac, simulateur iPhone, émulateur Android, Ubuntu dans Docker, runner Windows de GitHub Actions). **Présentation en ligne : <https://jesuisj.github.io/metro-pocket/>** — une page statique (FR/EN/KO ; le coréen n’existe que sur cette page, les applications sont en FR/EN) consultable sur téléphone et ordinateur sans rien installer. Ce n’est pas l’application : elle montre de vraies captures et des données DEMO uniquement. Source : [`docs/demo/index.html`](../demo/index.html), utilisable aussi hors ligne.

## 1. Qui a fait quoi

C’est un projet de **développement produit assisté par IA**. Les rôles sont volontairement séparés :

| Rôle | Responsabilités |
|---|---|
| **Product Owner** (propriétaire du dépôt) | Idée et exigences, choix du design, priorités, autorisations (comptes, installations, publication), recette de chaque application. **N’écrit pas le code.** |
| **ChatGPT** | Aide à la planification : premiers documents, consignes de tâche, analyse des rapports. |
| **Claude Code** (agent de développement IA) | Recherche technique, architecture, tout le code des applications, tests, CI, débogage, Git, Issues GitHub et documentation. |

Les décisions prises ensemble (proposition de l’IA, décision de la Product Owner ou du Product Owner) sont tracées dans [`docs/AI_WORKFLOW.md`](../AI_WORKFLOW.md) (en coréen).

## 2. Le problème et la réponse

- **Problème :** le soir, savoir *si* l’on peut encore rentrer et *quand* partir oblige à croiser le dernier métro, les correspondances, le temps de marche et le passage après minuit. Quelques minutes d’écart suffisent pour rater le dernier trajet.
- **Réponse :**
  - l’élément le plus grand à l’écran est le temps restant avant l’heure de départ conseillée (marge de 5 minutes) ;
  - le dernier trajet complet et le prochain train, avec « Attrapable / Juste / Trop tard » ;
  - `+1` signale les heures après minuit ;
  - toute information non vérifiée devient l’état **UNKNOWN** plutôt qu’une supposition.

## 3. Cinq applications natives, aucune interface partagée

| Plateforme | Langage · UI | Exécution | Recette |
|---|---|---|---|
| macOS | Swift · SwiftUI | Mac réel (`.app`) | Approuvée (27/11/2026) |
| iOS | Swift · SwiftUI (même paquet Swift que macOS) | Simulateur iPhone | Approuvée (05/12/2026). iPhone réel non testé |
| Android | Kotlin · Jetpack Compose | Émulateur, API 36 | Approuvée (09/12/2026). Téléphone réel non testé |
| Linux | C11 · GTK 4 · CMake | Ubuntu 24.04 dans Docker, via VNC | Approuvée (10/12/2026). PC Linux réel non testé |
| Windows | C# · .NET 10 · WinUI 3 | Runner GitHub Actions Windows Server 2025 | Vérification automatique approuvée (12/12/2026). PC réel et recette visuelle en attente |

Ni Flutter, ni Electron, ni web view : chaque interface est écrite en natif. Les plateformes ne partagent que **des données et des règles** (`shared/`) : contrat de données JSON, 10 scénarios DEMO avec résultats attendus, 118 clés de traduction FR/EN, jetons de couleur et une sortie de référence indépendante.

## 4. Fonctionnalités (toutes sur données DEMO)

- 3 écrans : Accueil, Détail du trajet, Réglages.
- Départ conseillé, compte à rebours, prochain train et possibilité de l’attraper, `+1` après minuit, fuseau Europe/Paris et changements d’heure.
- 6 états de Mochi : `IDLE`, `READY`, `RUN`, `DEADLINE_PASSED`, `MISSED`, `UNKNOWN` — jamais la couleur seule, toujours texte et dessin.
- Bascule français / anglais.
- Adresse du domicile et station de départ manuelle enregistrées uniquement sur l’appareil.
- 14 scénarios DEMO et une horloge DEMO (pause, redémarrage) pour la recette.
- Mode Compact : **macOS uniquement**.
- Pas encore réalisé : données réelles, recherche d’adresse, GPS, itinéraires alternatifs, favoris, notifications.

## 5. Architecture en un paragraphe

Chaque application suit les mêmes couches : **UI native → logique métier → `TransitDataProvider` → scénarios DEMO (aujourd’hui) ou PRIM (plus tard)**. Chaque réponse porte `source` (`demo` | `prim`) et `fetchedAt` ; si la source est DEMO, le badge est toujours visible et ne peut pas être masqué. Si PRIM échoue plus tard, l’application affichera une erreur ou des données périmées — elle ne basculera jamais en silence vers les données DEMO. Détails : [`docs/ARCHITECTURE.md`](../ARCHITECTURE.md), conception des données réelles : [`docs/REALTIME_DATA_DESIGN.md`](../REALTIME_DATA_DESIGN.md) (en coréen).

## 6. Preuves de qualité

| Cible | Contrôles automatiques | Dernier résultat |
|---|---|---|
| Ressources communes | Balayage de référence (3 fuseaux), clés FR/EN, couleurs, scénarios | CI réussie |
| macOS | `swift test` 79 + build `.app` | Local et CI réussis |
| iOS | XCUITest 7 (vrais appuis et saisies, noms accessibles) | 7/7 |
| Android | Core 66 (local et CI). La CI exécute 9 contrôles de build et d’APK (tests core, APK debug et de test, permissions, fichiers communs) et compile seulement les tests UI. Les 9 tests UI sur émulateur et les 40 vérifications d’exécution sont locaux | CI build/APK 9/9. Local : tests UI 9/9, vérifications 40/40 trois fois de suite |
| Linux | ctest 56 × 3 fuseaux, ASan/UBSan/Valgrind, contrôle négatif, 109 vérifications de l’app GTK | Local 109/109 trois fois de suite, CI réussie |
| Windows | Core 78 (Windows + Ubuntu, 3 fuseaux), contrôle négatif, 215 vérifications GUI | CI 215/215 sur 3 passes consécutives |

- **Référence indépendante :** une implémentation Python écrite uniquement à partir des règles (sans lire le code des applications) calcule 9 scénarios minute par minute — 1 359 lignes. Les logiques Swift, Kotlin, C et C# doivent la reproduire ligne à ligne. La première comparaison a trouvé 375 lignes différentes, toutes dues à 3 cas limites absents de la spécification ; ils ont été tranchés et documentés dans [`docs/RULES_REFERENCE.md`](../RULES_REFERENCE.md).
- **Contrôles négatifs :** chaque nouveau contrôle est d’abord lancé sur une entrée volontairement fausse (ligne de référence corrompue, contrôle sans nom, fausse clé) pour prouver qu’il sait échouer.
- **7 workflows GitHub Actions** (`shared`, `apple`, `android`, `linux`, `windows`, `secrets`, `pages`) sur des runners standard gratuits, actions épinglées par SHA, jeton en lecture seule.
- Preuves complètes et liens des exécutions : [`docs/TEST_REPORT.md`](../TEST_REPORT.md) (en coréen). Un test non exécuté n’est jamais déclaré réussi.

## 7. Vie privée et sécurité

- Aucun compte, aucune mesure d’audience, aucun appel réseau dans les applications actuelles (Android ne demande pas l’autorisation Internet).
- L’adresse reste sur l’appareil (fichier de réglages Linux en `0600`) ; les journaux ne contiennent jamais de lieux — vérifié automatiquement sous Linux et Windows.
- Captures et tests utilisent uniquement des adresses fictives.
- Avant chaque push, `scripts/secret-scan.sh` analyse tout l’historique Git, les fichiers indexés, le texte contenu dans les images et les e-mails des auteurs. Le même contrôle, plus un auto-test avec une fausse clé générée aléatoirement, tourne en CI.
- Gestion prévue de la clé d’API : la clé PRIM personnelle de chaque utilisateur, stockée dans le coffre d’identifiants du système, jamais journalisée, seuls les 4 derniers caractères affichés.

## 8. Lancer le projet

Voir le [README](../../README.md) (en coréen, commandes en anglais). En bref : `sh scripts/build-macos-app.sh`, `sh scripts/build-ios-sim.sh`, `sh scripts/android-app.sh run`, `sh scripts/test-linux-app.sh` (Docker), et l’artefact `MetroPocket-win-x64` du workflow `windows` pour Windows (non signé).

## 9. Limites (liste honnête)

- Pas encore de données réelles : l’obtention de la clé PRIM est bloquée côté fournisseur (le portail se rechargeait en boucle) ; aucune requête réelle n’a été faite.
- Seul le Mac a été testé sur matériel réel. iOS, Android, Linux et Windows ont été vérifiés sur simulateur, émulateur, Docker ou runner CI.
- Lecteurs d’écran (VoiceOver, TalkBack, Orca, Narrateur) non testés.
- Pas de signature de code, de notarisation, de publication en boutique ni de paquet Linux.
- Quelques détails de mise en page Linux/Windows diffèrent du design approuvé et attendent une décision après recette visuelle.

## 10. Feuille de route

1. Clé PRIM (action Product Owner) et confirmation des conditions d’utilisation.
2. Première vérification réelle limitée à 20 requêtes, après accord explicite ; conversion vers le contrat commun.
3. Fournisseur PRIM sur les cinq plateformes, avec erreurs, cache et données périmées visibles.
4. Recette sur appareils réels et avec lecteurs d’écran (PC Windows en premier).
5. Distribution signée — décision séparée. Un prototype matériel de porte-clés reste une idée pour plus tard, non commencée.

---
Code et documents : MIT. Données de transport (à venir) © Île-de-France Mobilités, sous leur propre licence. Polices : SIL OFL 1.1.
