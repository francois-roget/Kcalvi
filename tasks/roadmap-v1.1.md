# Feuille de route V1.1

Tout ce qui a été reporté, écarté du MVP ou repéré comme manquant pendant la réécriture native.
Taille indicative : **S** moins de 2 heures, **M** une demi-journée, **L** une journée ou plus.
Dernière mise à jour : 24 décembre 2026.

## A. Reporté par décision du propriétaire

| Point | Détail | Taille |
|-------|--------|--------|
| Rappels du soir | Notification locale (heure réglable, par défaut 20 h 30), permission demandée à l'activation, pas de rappel si la journée est déjà encodée, texte bienveillant (RM13), renvoi vers les réglages iOS en cas de refus. L'interrupteur du design 2q reviendrait dans Réglages. | M |
| Export des données | Fichier JSON complet (profil, aliments, recettes, journal, activités, pesées) partagé par la feuille de partage iOS. Ligne « Exporter mes données » du design 2q. | S à M |
| Import des données | Restauration depuis l'export JSON : fusion, doublons, validation. À livrer avec l'export, sinon ce n'est qu'une sauvegarde en lecture seule. | L |

## B. Hors périmètre V1 selon le plan de sprints

| Point | Détail | Taille |
|-------|--------|--------|
| Scanner de code-barres | Création d'un aliment à partir d'un code-barres, via l'API Open Food Facts v2 (code-barres uniquement, jamais la recherche par nom). Premier usage du réseau : audit de sécurité, fiche de confidentialité, crédit « Données Open Food Facts ». Voir `docs/nutrition-data-analysis.md`, sections 2.2 et 9. | L |
| Base Ciqual embarquée | **Remonté en priorité le 29 décembre 2026** : Sprint 9 dans `specs/SPRINTS.MD`. | L |
| Apple Santé | Lecture du poids et des activités. | L |
| ~~iCloud~~ | Écarté le 24 décembre 2026 : on reste sur SQLite local. Estimation faite (6 à 9 jours, risques : purge locale à la déconnexion iCloud, schéma de production figé, doublons de profil) ; à rouvrir seulement si un second appareil devient un besoin. | (L) |
| Export CSV et PDF | En plus du JSON. | M |

## C. Fonctions du design ou des specs non faites

| Point | Origine | Taille |
|-------|---------|--------|
| **Retrouver et restaurer un aliment archivé** | RM15 : « Archiver » existe, mais aucun écran ne liste les aliments archivés : ils disparaissent sans retour possible. Reporté en V1.1 par le propriétaire (24 décembre 2026) ; à traiter en premier. | S |
| Modifier une activité | Aujourd'hui on peut seulement la supprimer et la recréer. | S |
| Modifier ou supprimer une entrée depuis Aujourd'hui | Possible seulement dans Journal. | S |
| Recettes : champ « Poids total » | Design et specs des recettes. | S |
| Recette : « Ajouter au repas » depuis son détail | Design. | S |
| Aujourd'hui : lien « Tout voir » | Design. | S |
| Budget hebdomadaire : naviguer dans les semaines passées | Design 2o. | M |
| Message hebdomadaire de F24 avec les totaux (« 11 050 / 11 200 ») | Aujourd'hui seul le toast du badge l'annonce. | S |
| Séries hebdomadaires (« 4 semaines complètes ») | F23. | M |
| Progression sur les badges à débloquer (« 5 / 7 ») | Design 2p. | M |
| « Journal complet » avec marquage explicite « rien consommé » | Spec F21 ; aujourd'hui il faut les quatre repas encodés. | M |
| Badges des semaines passées recalculés quand l'objectif change | Seule la semaine courante et la précédente le sont. | S |
| Unité de poids (livres) | F31 la liste ; l'app est en kg seulement. Reporté en V1.1 par le propriétaire (24 décembre 2026). | M |

## D. Qualité, accessibilité et dette

| Point | Détail | Taille |
|-------|--------|--------|
| Passe accessibilité grandes tailles | Écrans des sprints 4 à 8 jamais vus aux tailles d'accessibilité ; titre large coupé à AX3 ; espacement du grand chiffre du héros (suivi -1,6). | M |
| Symboles SF des macros | `fish.fill`, `carrot.fill`, `drop.fill` non vérifiés dans l'app SF Symbols. | S |
| Mode sombre | L'app est en mode clair uniquement. | L |
| Minimum iOS | iOS 27 retenu ; les consignes du design disent « iOS 26 minimum ». | S |
| Anglais et autres langues | Français seulement ; les chaînes passent déjà par le catalogue. | M |
| Tests d'interface manquants | Onboarding complet, modification d'un aliment, recherche, favoris, formulaire d'activité, journée précédente, copie d'un repas ou d'une journée, suppression d'une pesée. | M |
| Intégration continue | Workflow GitHub Actions (tests unitaires, puis tests d'interface sur simulateur). | M |
| Titre « Journée à démarrer » aux tailles d'accessibilité | Ajouté dans le héros ; à contrôler avec la passe d'accessibilité. | S |

## E. Issus de l'audit de sécurité (`tasks/security-audit.md`)

| Point | Détail | Taille |
|-------|--------|--------|
| Effacement complet du magasin | Supprimer les fichiers SwiftData à la réinitialisation plutôt que les lignes. | S |
| Verrouillage Face ID | Optionnel. | M |

## F. Écarté volontairement (pour mémoire, à ne pas reprendre sans nouvelle décision)

| Point | Raison |
|-------|--------|
| Protection `NSFileProtectionComplete` des fichiers | Décision du 24 décembre 2026 : comportement par défaut d'iOS conservé (audit M1). |
| Voile de confidentialité du sélecteur d'apps | Décision du 24 décembre 2026 : refusé (audit M2). |
| Synchronisation iCloud (SwiftData avec CloudKit) | Décision du 24 décembre 2026 : on reste sur SQLite local. |
| « Supprimer quand même » sur un aliment utilisé (RM15) | Casserait les recettes concernées. Archiver et Annuler restent les seules options. |
| Interrupteurs « Budget hebdomadaire » et « Semaine commençant lundi » | Le budget est toujours affiché (RM09 à RM12) et la semaine commence toujours le lundi (RM12) : ils ne feraient rien. |
| Android | Abandonné ; l'app est iOS seulement. |
