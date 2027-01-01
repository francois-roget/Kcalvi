# Apple Santé : scénarios de test sur appareil (version 1.1)

Build TestFlight : 1.1.0 (7), groupe interne. Lecture seule, premier plan seulement.
Colonne « Résultat » à remplir : OK, KO (avec ce qui s'est passé) ou non testé.

## Déjà vérifié (31 décembre 2026 et 1 janvier 2027)

- Archive signée : droit `com.apple.developer.healthkit` présent, profil « Kcalvi App Store HealthKit » (contrôle `codesign` sur l'IPA).
- Simulateur, vraie fenêtre d'autorisation : elle liste Poids, Énergie active et Séances, en « Read Access » seulement, avec notre texte d'explication.
- Simulateur, refus : alerte d'iOS (« You can turn on health data categories later in the Health app »), puis Réglages affiche l'interrupteur allumé et « Aucune donnée reçue » avec le chemin Partage, Apps, Kcalvi.
- Premier envoi (build 6) refusé par App Store Connect (erreur 90683) : `NSHealthUpdateUsageDescription` est exigée même en lecture seule. Corrigé dans le build 7.

## À faire sur l'iPhone (toi)

Préparation : avoir dans Santé au moins un poids récent, un poids vieux de plus de 12 mois, une séance récente avec une montre ou une app qui mesure l'énergie, une séance de plus de 90 jours. Ouvrir Kcalvi, Réglages.

| # | Scénario | Attendu | Résultat |
|---|----------|---------|----------|
| 1 | Activer « Lire Apple Santé », tout autoriser | La fenêtre iOS s'ouvre, puis « Dernière synchro » s'affiche | |
| 2 | Regarder l'historique du poids | Les poids des 12 derniers mois sont là, marqués « Apple Santé », pas celui de plus de 12 mois | |
| 3 | Regarder les activités du jour et du Journal | Les séances des 90 derniers jours, pas celle de plus de 90 jours | |
| 4 | Énergie d'une séance | Les kcal correspondent à l'énergie active de la séance dans Santé (0 kcal si Santé n'en a pas) | |
| 5 | Fermer et rouvrir Kcalvi trois fois | Aucun doublon de poids ni de séance | |
| 6 | Supprimer un poids et une séance dans l'app Santé, rouvrir Kcalvi | Ils disparaissent de Kcalvi | |
| 7 | Ajouter un poids dans Santé, rouvrir Kcalvi | Il apparaît, et le poids actuel du profil le suit | |
| 8 | Peser à la main le même jour qu'un poids Santé | La pesée Santé s'affiche, la manuelle est masquée | |
| 9 | Supprimer ce poids Santé dans Santé, rouvrir Kcalvi | La pesée manuelle réapparaît | |
| 10 | Essayer de supprimer un poids ou une séance marqué « Apple Santé » dans Kcalvi | Impossible (rien ne se passe) | |
| 11 | Éteindre l'interrupteur, ajouter un poids dans Santé, rouvrir Kcalvi | Le nouveau poids n'arrive pas, ce qui est déjà importé reste | |
| 12 | Le rallumer | La lecture reprend et rattrape le poids manquant | |
| 13 | Retirer l'accès dans Santé (Partage, Apps, Kcalvi), rouvrir Kcalvi | Pas de plantage ; l'état reste cohérent | |
| 14 | Réinitialiser l'application | Tout disparaît, interrupteur éteint | |
| 15 | Refaire l'onboarding, rallumer l'interrupteur | Nouvel import complet, aucun doublon | |
| 16 | Refuser l'autorisation dès la première fenêtre (après une réinstallation ou une réinitialisation de la confidentialité) | « Aucune donnée reçue » avec le chemin pour autoriser | |

## Points à noter en plus

- Le texte de la fenêtre iOS est-il lisible sur l'iPhone (français) ?
- L'énergie des séances anciennes sans statistiques : combien affichent 0 kcal ?
- Un lien direct vers l'app Santé serait-il utile au scénario 16 ? Non ajouté, faute de pouvoir le vérifier.
