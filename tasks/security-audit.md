# Audit de sécurité : Kcalvi (iOS natif)

**Plateforme** : iOS 27, iPhone uniquement
**Date** : 24 décembre 2026, mis à jour le 1 janvier 2027 pour Apple Santé (version 1.1, voir la section dédiée)
**Périmètre** : branche `to-native-swift`, code `App/` et `Packages/`, configuration `project.yml`, binaire Release
**Niveau de risque global** : **faible**. L'app est 100 % locale : pas de compte, pas de réseau, pas de SDK tiers.

Le skill `audit-xcode-security-settings` cité dans le plan n'est pas installé. J'ai appliqué le skill `security` (revue iOS) et vérifié les réglages Xcode à la main.

## Synthèse

| Catégorie | État | Constats |
|-----------|------|----------|
| Stockage sécurisé | ⚠️ | 2 moyens (classe de protection, aperçu du sélecteur d'apps), 1 faible (effacement) |
| Authentification | ✅ sans objet | Pas de compte ni de secret ; aucun verrouillage biométrique (voir recommandations) |
| Réseau | ✅ | Aucun code réseau |
| Plateforme et build | ✅ | 1 correction faite (manifeste de confidentialité) |

## Ce qui a été vérifié

| Contrôle | Méthode | Résultat |
|----------|---------|----------|
| Keychain, biométrie, CryptoKit | Recherche dans `App/` et `Packages/` | Aucun usage, aucun besoin : pas de secret à stocker |
| Réseau | Recherche de `URLSession`, `URLRequest`, `http://`, `WKWebView`, `NWConnection`, `openURL` | Aucun usage (seule occurrence : l'URL de la licence de la police, dans un `.txt`) |
| Stockage hors SwiftData | Recherche de `UserDefaults`, `AppStorage`, `FileManager`, `SceneStorage` | 24 déc. : aucun usage. **Depuis la 1.1** : `UserDefaults` garde l'interrupteur Apple Santé et un drapeau « des données sont déjà arrivées » (aucune donnée de santé), déclaré au manifeste. Le reste est dans le magasin SwiftData |
| Journaux | Recherche de `print`, `NSLog`, `os_log`, `Logger`, `dump` | Aucun : aucune donnée de santé écrite dans les journaux |
| Secrets en dur | Recherche de `api_key`, `secret`, `password`, `token`, clés privées ; fichiers `.p8 .p12 .pem .key .mobileprovision .env` suivis par Git | Aucun |
| Code de debug en production | Build Release, puis `strings` sur le binaire | Aucune des chaînes `-reset-data`, `-seed-sample-data`, `-show-*`, `seedSampleData` ; pas de `Kcalvi.debug.dylib` |
| Droits (entitlements) | `codesign -d --entitlements` sur l'app Release | 24 déc. : aucun droit. **Depuis la 1.1** : `com.apple.developer.healthkit` et `healthkit.access` vide (fichier `App/Kcalvi.entitlements`), rien d'autre : pas de groupe d'apps, pas de partage de trousseau, pas d'accès en arrière-plan |
| Info.plist | Lecture du fichier compilé | Pas d'exception ATS, pas de schéma d'URL, pas de partage de fichiers (`UIFileSharingEnabled` absent), **depuis la 1.1** deux descriptions d'usage Santé : `NSHealthShareUsageDescription` (lecture) et `NSHealthUpdateUsageDescription` (exigée par App Store Connect, précise que rien n'est écrit) |
| Chiffrement à déclarer | Info.plist | `ITSAppUsesNonExemptEncryption = false` |
| Réglages de build Release | `xcodebuild -showBuildSettings` | `ENABLE_TESTABILITY = NO`, optimisation `-O`, `STRIP_INSTALLED_PRODUCT = YES`, concurrence stricte Swift 6 |
| Messages d'erreur | Lecture de `DomainError+Localized.swift` | Texte construit depuis le code d'erreur ; le détail technique (`reason`) n'est jamais affiché |
| Dépendances | `project.yml` | Deux paquets locaux seulement, aucun paquet distant ; police Manrope sous licence OFL, fichier de licence embarqué |
| Validation des entrées | Tests Domain et Persistence | Valeurs négatives refusées (RM14), plages d'âge, taille et poids, quantités strictement positives |

## 🟡 Priorité moyenne (décidés par le propriétaire)

### M1. Classe de protection des données : `CompleteUntilFirstUserAuthentication` par défaut

**Risque** : le journal alimentaire, le poids et l'objectif sont des données de santé au sens large. Par défaut, iOS rend le fichier lisible dès le premier déverrouillage après le démarrage, même si l'appareil se reverrouille ensuite.
**Option** : droit `com.apple.developer.default-data-protection = NSFileProtectionComplete` (fichiers illisibles appareil verrouillé).
**Contrepartie** : une écriture en cours au moment du verrouillage peut échouer. L'app n'écrit que sur action de l'utilisateur au premier plan, et n'a ni tâche de fond ni notification (rappels reportés en V1.1), donc le risque est faible. Il faut l'activer aussi comme capacité sur l'identifiant d'app, et le tester sur un vrai appareil.
**Décision du propriétaire (24 décembre 2026)** : on garde le comportement par défaut d'iOS. Rien à faire.

### M2. Aperçu du sélecteur d'apps

**Risque** : quand l'app passe en arrière-plan, iOS en garde une capture visible dans le sélecteur d'apps. Elle peut montrer les calories, le poids et le journal.
**Option** : un voile de confidentialité affiché tant que la scène n'est pas active (`scenePhase`).
**Contrepartie** : environ une heure ; à vérifier qu'il ne perturbe pas les tests d'interface.
**Décision du propriétaire (24 décembre 2026)** : refusé. Pas de voile de confidentialité.

## 🟢 Priorité faible

### L1. ✅ Résolu le 1 janvier 2027 : l'effacement supprimait les lignes, pas le fichier

« Réinitialiser l'application » supprime tous les enregistrements puis sauvegarde. Les pages libérées du fichier SQLite peuvent conserver des fragments jusqu'à leur réutilisation. Le fichier reste chiffré par iOS et protégé par le code de l'appareil, donc le risque réel est très limité. Le texte du dialogue dit « supprimés définitivement » : acceptable, mais une suppression complète des fichiers du magasin (avec recréation du conteneur) serait plus fidèle. **Correction (1.1)** : après la suppression des lignes, la réinitialisation vide le journal SQLite (`wal_checkpoint(TRUNCATE)`) et exécute `VACUUM`, qui réécrit le fichier sans pages libres. Un test écrit une entrée marquée dans un magasin sur fichier, réinitialise, et vérifie que le texte n'est plus dans le fichier ni dans son journal (il échoue sans le `VACUUM`). Le fichier n'est pas supprimé : il reste le même, vidé.

### L2. `try!` dans `AppEnvironment.preview`

Un utilitaire de prévisualisation utilise `try!` sur un conteneur en mémoire, qui ne peut pas échouer en pratique. Seuls les `#Preview` et les tests l'appellent, jamais le code de l'app. Je voulais le placer sous `#if DEBUG`, mais les `#Preview` sont compilés en Release aussi et la compilation casse. **Risque accepté**.

### L3. Pas de verrouillage de l'app (Face ID)

Quelqu'un qui tient l'iPhone déverrouillé voit le journal. C'est le comportement standard des apps de suivi, et la plupart n'ajoutent pas de verrou. À envisager en V1.1 seulement si le public le demande.

### L4. Sauvegardes

Le magasin est inclus dans les sauvegardes iCloud et iTunes de l'utilisateur. C'est voulu : sans export (reporté en V1.1), la sauvegarde de l'appareil est la seule protection contre la perte de données. Pour la fiche de confidentialité de l'App Store : « Données non collectées », puisque rien ne quitte l'appareil vers le développeur.

### L5. Équipe de signature vide

`DEVELOPMENT_TEAM` est vide dans `project.yml`. Ce n'est pas un défaut de sécurité, mais il faudra le renseigner pour signer, archiver et envoyer sur TestFlight.

## ✅ Corrigé pendant l'audit

- Ajout de `App/PrivacyInfo.xcprivacy` : pas de suivi, aucune donnée collectée, aucune API à raison requise déclarée. Vérifié : le fichier est embarqué dans l'app Release.
- 1 janvier 2027 : `UserDefaults` est devenu utilisé (interrupteur Apple Santé) : déclaré au manifeste avec la raison `CA92.1` (lecture et écriture de données propres à l'app). Sans cela l'envoi à App Store Connect aurait été refusé.

## ✅ Points forts

- Aucun réseau, aucune dépendance distante, aucun SDK : la surface d'attaque est quasi nulle.
- Aucun secret, aucune clé, aucun droit superflu.
- Code de debug (réinitialisation, données d'exemple, écrans directs) exclu du binaire Release, **vérifié sur le binaire**.
- Toutes les suppressions destructrices sont confirmées ; la réinitialisation est testée de bout en bout, annulation comprise.
- L'historique du journal est figé (RM16) et les saisies sont validées dans Domain avant toute écriture.
- Aucune donnée personnelle dans les journaux ni dans les messages d'erreur.

## Apple Santé (version 1.1, 1 janvier 2027)

Lecture seule de `HealthKit` : poids, séances d'entraînement et énergie active de ces séances. Risque ajouté : **faible**, car les données Santé arrivent dans le même magasin local que le reste et n'en sortent pas.

| Contrôle | Méthode | Résultat |
|----------|---------|----------|
| Aucune écriture dans Santé | `requestAuthorization(toShare: [])` ; la fenêtre d'iOS ne propose que « Read Access » (vérifié dans le simulateur) | Lecture seule. App Store Connect (erreur 90683) exige quand même `NSHealthUpdateUsageDescription` : elle est présente et dit que rien n'est écrit |
| Un seul module importe HealthKit | Test Domain (« Domain never imports HealthKit ») et structure des paquets | `Packages/Health` seulement |
| Aucun réseau, aucune journalisation | Tests de lecture du code : paquet Health (réseau, `print`, `NSLog`, `os_log`, `Logger`, `UserDefaults`) et tout `App/` (réseau, `print`, `NSLog`, `os_log`, `Logger`, `dump`) | Aucune occurrence |
| Données Santé hors du magasin | `UserDefaults` ne garde que l'interrupteur et un drapeau booléen ; les ancres sont dans le magasin SwiftData | Aucune donnée de santé ailleurs |
| Messages d'erreur | `HEALTH_UNAVAILABLE` : le texte affiché vient du code, le détail technique (`reason`) n'est jamais affiché | Conforme |
| Effacement | Test : poids, activités, ancres et état de synchronisation disparaissent ; fichier vidé (L1) ; interrupteur éteint | Conforme |
| Entrées importées | Non supprimables dans l'app ; réapparaîtraient à la relecture | Voulu |
| Code de test dans le binaire Release | `strings` sur le binaire : `-fake-health`, `-reset-data`, `-seed-sample-data` absents | Seul le nom de la classe `FakeHealthGateway` reste (elle est compilée partout pour les aperçus) ; elle n'est jamais utilisée hors tests et `-fake-health`, option absente du binaire |
| Manifeste de confidentialité | Lecture du fichier | `UserDefaults` déclaré (`CA92.1`) ; HealthKit n'est pas une API à raison requise ; aucune donnée collectée |

**À décider (propriétaire)** : M1 (protection complète des fichiers) a été refusée le 24 décembre, avant l'arrivée de données Santé. Le poids et les séances sont plus sensibles que le journal seul. Décision à rouvrir ou à confirmer ; je ne l'ai pas rouverte.

## Non vérifié

- L'acceptation du manifeste de confidentialité par App Store Connect : elle ne se constate qu'à l'envoi du premier build.
- Le comportement de la protection des données sur un iPhone réel : le simulateur ne l'applique pas.
- Aucun outil d'analyse statique tiers (Semgrep, MobSF) n'a été exécuté : l'audit repose sur la lecture du code, des recherches ciblées et l'inspection du binaire.
- Aucun test sur appareil physique, donc ni la fenêtre d'autorisation HealthKit ni le droit HealthKit d'un binaire signé (le contrôle `codesign` du droit se fera sur l'archive, en #52).

## Plan d'action

1. ~~M1 : `NSFileProtectionComplete`~~ : décidé, comportement par défaut conservé.
2. ~~M2 : voile du sélecteur d'apps~~ : décidé, refusé.
3. **[Avant TestFlight]** Renseigner l'équipe de signature (L5) et vérifier le manifeste au premier envoi.
4. ~~L1 : effacement du fichier du magasin~~ : fait en 1.1 (`VACUUM`).
5. **[V1.1, optionnel]** Verrouillage Face ID (L3).
