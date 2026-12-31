# Feuille de route 1.1 à 1.4

Tout ce qui a été reporté, écarté du MVP ou repéré comme manquant pendant la réécriture native, rangé par version.
Taille indicative : **S** moins de 2 heures, **M** une demi-journée, **L** une journée ou plus.
Dernière mise à jour : 31 décembre 2026.

Le nom de ce fichier est conservé (`roadmap-v1.1.md`) parce que les issues du Sprint 3, fermées le 31 décembre 2026, y renvoient.

## Livré

| Version | Point |
|---------|-------|
| 1.0.0 (build 5) | Base Ciqual embarquée : recherche hors ligne, copie dans Mes aliments, écran « Sources de données » (PR #46, 30 décembre 2026). |

## Version 1.1 : Apple Santé

Priorité du propriétaire (31 décembre 2026). Décisions :
- Lecture seule du **poids** et des **activités** (séances avec leur énergie active, pas la dépense active quotidienne : sinon double comptage dans le budget).
- **Santé gagne** sur une saisie manuelle, **sans rien détruire** : la journée affiche la valeur Santé si elle existe, sinon la valeur manuelle. La saisie manuelle reste en base et revient si la valeur Santé disparaît.
- Synchro en **premier plan seulement** (à l'activation puis à chaque ouverture de l'app). Le mode arrière-plan reste une option ultérieure : il demande un droit supplémentaire, un gestionnaire de fin à chaque réveil, et un appareil réel pour les tests.
- Import initial borné : **12 mois** de poids, **90 jours** de séances.
- Les activités importées sont en lecture seule ; « Modifier une activité » ne concerne que les saisies manuelles.

| Étape | Détail | Taille |
|-------|--------|--------|
| 1. Fondation | Protocole `HealthRepository` dans `Domain`, types d'échantillons, conversion vers poids et activité, règle de conflit, tests avec un faux dépôt. | M |
| 2. Persistance | `SchemaV3` : identifiant de source (`health:<uuid>`) sur poids et activités, ancre de synchro, migration légère testée sur un vrai magasin V2. Poids du jour = Santé si présent, sinon manuel. | M |
| 3. Module `Packages/Health` | `HKHealthStore` isolé comme `Reference` l'est pour GRDB : requête ancrée, suppressions (`HKDeletedObject`), import borné, synchro idempotente grâce à l'identifiant de source. | M à L |
| 4. App | Interrupteur dans Réglages (désactivé par défaut), demande de permission, état « aucune donnée reçue » avec lien vers Réglages > Santé (un refus de lecture n'est pas détectable), clé `NSHealthShareUsageDescription` en français, droit HealthKit et capacité sur l'identifiant d'app. | M |
| 5. Vie privée et sécurité | Fiche de confidentialité et audit de sécurité mis à jour pour HealthKit ; effacement complet du magasin (fichiers SwiftData, pas seulement les lignes) pour que les données importées disparaissent à la réinitialisation. | S |
| 6. Test sur appareil | Échantillons ajoutés dans l'app Santé, contrôle des doublons et des suppressions, puis envoi TestFlight. | S |
| Autre | Modifier une activité (aujourd'hui, seulement supprimer et recréer). | S |
| Autre | Retrouver et restaurer un aliment archivé (RM15 : aucun écran ne les liste). | S |
| Autre | Confirmer la licence de l'édition 2025 de Ciqual sur sa page de dépôt (DOI `10.57745/RDMHWY`, en maintenance le 30 décembre). La Licence Ouverte v2.0 est appliquée d'après le PDF officiel ; la date affichée est la date de l'édition. | S |

## Version 1.2 : saisie plus rapide

| Point | Détail | Taille |
|-------|--------|--------|
| Scanner de code-barres | Création d'un aliment via l'API Open Food Facts v2 (code-barres seulement, jamais la recherche par nom). Premier usage du réseau : audit de sécurité, fiche de confidentialité, crédit « Données Open Food Facts » dans « Sources de données », contact du `User-Agent` à choisir avec le propriétaire. Voir `docs/nutrition-data-analysis.md`, sections 2.2 et 9. | L |
| Rappels du soir | Notification locale (heure réglable, par défaut 20 h 30), permission demandée à l'activation, pas de rappel si la journée est déjà encodée, texte bienveillant (RM13), renvoi vers les réglages iOS en cas de refus. | M |
| Relire les poids de portions Ciqual | 170 portions saisies à la main pour 145 aliments (valeurs usuelles, pas des données Ciqual), et le choix de l'aliment « par défaut » (par exemple « poulet » vers le filet grillé). | M |
| Intégration continue | Workflow GitHub Actions (tests unitaires, puis tests d'interface sur simulateur). | M |
| Modifier ou supprimer une entrée depuis Aujourd'hui | Possible seulement dans Journal. | S |
| Recette : « Ajouter au repas » depuis son détail | Design. | S |
| Recettes : champ « Poids total » | Design et specs des recettes. | S |
| Aliments absents de Ciqual | Skyr, edamame, granola, pad thaï, poke bowl, barre protéinée (mesure sur 200 saisies), marques et spécialités belges : création manuelle ou scan. | S |

## Version 1.3 : suivi et sauvegarde

| Point | Détail | Taille |
|-------|--------|--------|
| Import des données | Restauration depuis l'export JSON : fusion, doublons, validation. À livrer avec l'export, sinon ce n'est qu'une sauvegarde en lecture seule. | L |
| Export des données | Fichier JSON complet (profil, aliments, recettes, journal, activités, pesées) par la feuille de partage iOS. Ligne « Exporter mes données » du design 2q. | S à M |
| Budget hebdomadaire : semaines passées | Naviguer dans les semaines précédentes (design 2o). | M |
| Séries hebdomadaires | « 4 semaines complètes » (F23). | M |
| Progression sur les badges à débloquer | « 5 / 7 » (design 2p). | M |
| « Journal complet » explicite | Marquage « rien consommé » (spec F21) ; aujourd'hui il faut les quatre repas encodés. | M |
| Message hebdomadaire F24 | Totaux (« 11 050 / 11 200 ») ; aujourd'hui seul le toast du badge l'annonce. | S |
| Badges des semaines passées | Recalculés quand l'objectif change ; seules la semaine courante et la précédente le sont. | S |
| Aujourd'hui : lien « Tout voir » | Design. | S |
| Enrichir les alias Ciqual | À partir du journal local des recherches sans résultat. Il existe mais n'a pas d'écran : l'export (partage du CSV) et l'effacement restent à faire. | S |

## Version 1.4 : finitions

Version la plus chargée en volume : elle peut déborder sur une 1.5 sans conséquence.

| Point | Détail | Taille |
|-------|--------|--------|
| Mode sombre | L'app est en mode clair uniquement. | L |
| Passe accessibilité grandes tailles | Écrans des sprints 4 à 8 jamais vus aux tailles d'accessibilité ; titre large coupé à AX3 ; espacement du grand chiffre du héros (suivi -1,6) ; titre « Journée à démarrer » à contrôler. | M |
| Tests d'interface manquants | Onboarding complet, modification d'un aliment, recherche, favoris, formulaire d'activité, journée précédente, copie d'un repas ou d'une journée, suppression d'une pesée. | M |
| Unité de poids (livres) | F31 la liste ; l'app est en kg seulement. | M |
| Anglais et autres langues | Français seulement ; les chaînes passent déjà par le catalogue. | M |
| Export CSV et PDF | En plus du JSON. | M |
| Verrouillage Face ID | Optionnel (audit de sécurité). | M |
| Symboles SF des macros | `fish.fill`, `carrot.fill`, `drop.fill` non vérifiés dans l'app SF Symbols. | S |
| Minimum iOS | iOS 27 retenu ; les consignes du design disent « iOS 26 minimum ». | S |
| Mise à jour annuelle de Ciqual | Remplacer `ciqual.sqlite` (procédure dans `AGENTS.md`), puis refaire la mesure de couverture. Les aliments déjà copiés gardent leurs valeurs. | S |

## Écarté volontairement (pour mémoire, à ne pas reprendre sans nouvelle décision)

| Point | Raison |
|-------|--------|
| Synchronisation iCloud (SwiftData avec CloudKit) | Décision du 24 décembre 2026 : on reste sur SQLite local. Estimation faite (6 à 9 jours ; risques : purge locale à la déconnexion iCloud, schéma de production figé, doublons de profil) ; à rouvrir seulement si un second appareil devient un besoin. |
| Protection `NSFileProtectionComplete` des fichiers | Décision du 24 décembre 2026 : comportement par défaut d'iOS conservé (audit M1). |
| Voile de confidentialité du sélecteur d'apps | Décision du 24 décembre 2026 : refusé (audit M2). |
| « Supprimer quand même » sur un aliment utilisé (RM15) | Casserait les recettes concernées. Archiver et Annuler restent les seules options. |
| Interrupteurs « Budget hebdomadaire » et « Semaine commençant lundi » | Le budget est toujours affiché (RM09 à RM12) et la semaine commence toujours le lundi (RM12) : ils ne feraient rien. |
| Android | Abandonné ; l'app est iOS seulement. |
| Écriture dans Apple Santé | Seule la lecture est prévue (31 décembre 2026). |
| Synchro Santé en arrière-plan | Reportée : premier plan seulement en 1.1 ; à rouvrir si des données fraîches sans ouvrir l'app deviennent un besoin. |
