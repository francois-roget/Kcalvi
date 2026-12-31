# Analyse technique : données nutritionnelles par nom d'aliment

Statut : proposition, à valider. Rédigée le 29 décembre 2026.
Entrées : `NUTRITION_DATA_INSTRUCTIONS.md` (consignes), `specs/Kcalvi_Specifications_Produit_v1.0.md`, arbitrages du propriétaire du 29 décembre 2026.

## 0. État de vérification

- **Fichier Ciqual obtenu le 29 décembre 2026** : édition **2025_11_03**, 5 fichiers XML (`alim`, `alim_grp`, `const`, `compo`, `sources`), 3 484 aliments, 74 constituants, 257 816 lignes de composition. Les sections 3, 8 et 10 sont maintenant **mesurées sur ce fichier** (prototype dans le dossier temporaire de session, pas dans le dépôt).
- **Licence de cette édition : toujours non confirmée sur la page de dépôt** (recherche.data.gouv, DOI `10.57745/RDMHWY`, en maintenance). L'app applique le texte de la Licence Ouverte v2.0 (Etalab), lu dans le PDF officiel : mention de la source et de la date de mise à jour, sans suggérer de caution. À reconfirmer sur la page avant la sortie (section 2.1).
- Vérifié pendant la rédaction : FTS5 avec `unicode61 remove_diacritics 2`, champs de l'API Open Food Facts v2 (appel réel), documentation GRDB, conditions de licence Open Food Facts, fiche data.gouv de Ciqual.
- **Correction par rapport à la première version de ce document** : les codes d'énergie étaient inversés (327 est le kJ, 328 est le kcal). Corrigé en 3.2.

## 1. Décisions retenues

| # | Décision | Origine |
|---|---|---|
| D1 | Base de référence **Ciqual embarquée**, SQLite en lecture seule, séparée des données utilisateur. | Consignes §2, confirmé |
| D2 | **Open Food Facts** uniquement pour le scan de code-barres, jamais pour la recherche par nom. | Consignes §2 |
| D3 | **Aucun LLM ne produit de valeur nutritionnelle** dans le périmètre actuel. La question est rouverte pour la V2 (section 13). | Consignes §2, tranché le 29/12 |
| D4 | Un aliment choisi dans la référence est **copié** dans la bibliothèque de l'utilisateur (`Food` SwiftData). Le journal ne pointe jamais vers la référence. | Propriétaire, 29/12 |
| D5 | **Ciqual passe en priorité maintenant** (il était en V1.1 dans les specs). Le scan OFF reste après. | Propriétaire, 29/12 |
| D6 | Base de référence lue avec **GRDB** ; base utilisateur reste **SwiftData**. | Propriétaire, 29/12 (section 5) |
| D7 | Photo et voix : idées conservées pour plus tard, hors de cette analyse. | Propriétaire, 29/12 |

## 2. Licences et crédits obligatoires

Je ne suis pas juriste : les obligations ci-dessous sont lues dans les textes publiés, à confirmer avant la mise en ligne sur l'App Store.

### 2.1 Ciqual (ANSES)

- La fiche data.gouv du jeu de données indique la **Licence Ouverte** (identifiant `fr-lo`), c'est-à-dire la licence Etalab. Cette fiche précise que le jeu est désormais publié sur recherche.data.gouv dans une version actualisée qui « annule et remplace » l'ancienne. **La licence de cette nouvelle publication n'a pas pu être lue** (maintenance) : à confirmer au téléchargement.
- Obligation de la Licence Ouverte : **mentionner la source et la date de dernière mise à jour** des données. L'ANSES demande par ailleurs une citation du type « Anses. 2025. Table de composition nutritionnelle Ciqual » avec l'URL `https://ciqual.anses.fr/`.
- Ne pas laisser croire à une validation par l'ANSES. Le logo de l'ANSES est protégé (autorisation écrite requise) : ne pas l'utiliser.
- Ce qu'on met dans l'app (proposition) : un écran **Réglages, « Sources de données »** avec « Table de composition nutritionnelle Ciqual, Anses, édition 2025, https://ciqual.anses.fr/ , licence Ouverte. Données reformatées et réduites à un sous-ensemble de constituants par Kcalvi. »

### 2.2 Open Food Facts (au moment du scan, phase ultérieure)

- Base sous **ODbL**, contenus individuels sous **DbCL**, **images sous CC BY-SA** (source : documentation OFF « License, be on the legal side »).
- Obligations de l'ODbL : **attribution** et **partage à l'identique** si on *redistribue publiquement* une base dérivée. Stocker sur l'iPhone de l'utilisateur les produits qu'il a scannés (cache personnel) n'est pas embarquer la base dans l'app, mais ce point est à relire dans l'ODbL avant la sortie.
- **Ne jamais télécharger ni afficher les images OFF** : on évite ainsi la licence CC BY-SA des images. Les champs demandés à l'API sont limités aux données textuelles et nutritionnelles.
- Crédit visible « Données Open Food Facts » avec lien, sur la fiche du produit scanné et dans « Sources de données ».
- Conditions d'API : `User-Agent` personnalisé obligatoire (`Kcalvi/<version> (<contact>)`, le contact reste à choisir : ne pas y mettre une adresse privée sans décision), **100 requêtes par minute** pour la lecture d'un produit, 10 par minute pour la recherche (qu'on n'utilise pas). Un dépassement renvoie un 503.
- Réseau : le scan sera le **premier usage du réseau** de l'app. Il faudra mettre à jour la fiche de confidentialité (le code-barres et l'adresse IP quittent l'appareil) et l'audit de sécurité (`tasks/roadmap-v1.1.md`, version 1.2, le prévoit déjà).

## 3. Inventaire des champs Ciqual

Structure **constatée** dans l'édition 2025_11_03 (UTF-8 avec BOM, chaque valeur entourée d'espaces à retirer) :

| Fichier | Contenu | Éléments |
|---|---|---|
| `alim_*.xml` | `ALIM` : `alim_code`, `alim_nom_fr`, `alim_nom_eng`, `alim_nom_sci`, `alim_grp_code`, `alim_ssgrp_code`, `alim_ssssgrp_code`, `facteur_Jones` | 3 484 |
| `alim_grp_*.xml` | `ALIM_GRP` : une ligne par (groupe, sous-groupe, sous-sous-groupe) avec libellés fr et eng ; le sous-sous-groupe « 000000 » avec le libellé « - » signifie « aucun » | |
| `const_*.xml` | `CONST` : `const_code`, `const_nom_fr` (unité entre parenthèses), `const_nom_eng`, `code_INFOODS` | 74 |
| `compo_*.xml` (66 Mo) | `COMPO` : `alim_code`, `const_code`, `teneur` (texte), `min`, `max`, `code_confiance`, `source_code` | 257 816 |
| `sources_*.xml` | références bibliographiques | non utilisé |

Le fichier de composition fait 66 Mo : l'outil de build le lit en flux (`XMLParser`, SAX), jamais en mémoire entière.

### 3.1 Champs d'aliment à conserver

| Champ cible | Type | Source Ciqual (vérifiée) | Usage |
|---|---|---|---|
| `source_id` | TEXT | code de l'aliment | identité stable, dédoublonnage à la copie |
| `name_fr` | TEXT | nom français | affichage |
| `group_code` + libellés de groupe (3 niveaux) | TEXT | groupe, sous-groupe, sous-sous-groupe | catégorie copiée dans `Food.category` |
| `name_norm` | TEXT | calculé au build | recherche |

### 3.2 Constituants à conserver

Le produit n'affiche aujourd'hui que six valeurs (kcal, protéines, glucides, lipides, fibres, sucres). On en stocke **dix** (décision Q7). **Codes vérifiés sur `const_2025_11_03.xml`.**

| Clé interne | Code | Libellé Ciqual | Unité | Champ Kcalvi |
|---|---|---|---|---|
| `energy_kcal` | **328** | Energie, Règlement UE N° 1169/2011 (kcal/100 g) | kcal | `Food.nutrition.calories` |
| `energy_kj` | **327** | Energie, Règlement UE N° 1169/2011 (kJ/100 g) | kJ | contrôle de cohérence |
| `protein` | 25000 | Protéines, N x facteur de Jones | g | `protein` |
| `carbs` | 31000 | Glucides | g | `carbs` |
| `sugars` | 32000 | Sucres | g | `Food.sugar` |
| `fat` | 40000 | Lipides | g | `fat` |
| `saturated_fat` | 40302 | AG saturés | g | futur |
| `fiber` | 34100 | Fibres alimentaires | g | `Food.fiber` |
| `salt` | 10004 | Sel chlorure de sodium | g | futur |
| `water` | 400 | Eau | g | futur (hydratation) |

Les 64 autres constituants (minéraux, vitamines, acides gras détaillés, cendres, alcool, polyols, amidon, cholestérol) sont exclus du fichier embarqué. **Alcool (60000) : à ajouter** (3 466 valeurs sur 3 484 aliments) si on veut contrôler la cohérence de l'énergie des boissons alcoolisées.

Protéines : deux colonnes existent (25000 « facteur de Jones » et 25003 « N x 6,25 »). Les deux ont les mêmes comptes de valeurs ; on garde 25000, qui est celle de la table de référence. Le facteur varie de 5,18 à 6,38 selon l'aliment (`facteur_Jones`).

### 3.3 Règles de lecture des valeurs

Les teneurs sont du texte. Aucune conversion directe en `Double`. Chaque cellule est classée dans un des quatre cas :

| Texte Ciqual | Qualificatif stocké | `value` | Valeur utilisée dans les calculs |
|---|---|---|---|
| `12,3` (virgule décimale) | `measured` | 12.3 | 12.3 |
| `traces` | `trace` | NULL | 0 |
| `< 0,5` | `lessThan` | 0.5 (le seuil) | 0 |
| `-` ou vide | `missing` | NULL | absent (nil) |
| tout autre format (par exemple un intervalle) | **échec du build** | | |

**Constaté sur les 257 816 lignes** : 151 981 nombres (virgule décimale), 83 246 tirets `-`, 20 075 seuils `< x`, 2 514 `traces`, et **aucune autre forme**. Le cas « format inconnu » ne s'est donc pas produit sur cette édition ; il reste une sécurité pour les éditions futures. Les champs `min` et `max` (intervalles) sont ignorés : seule `teneur` compte.

Le dernier cas est volontaire : le script de conversion s'arrête et liste la valeur inconnue plutôt que de la jeter en silence. Le rapport de build donne le nombre d'aliments et, par constituant, le nombre de valeurs mesurées, traces, seuils et manquantes.

Choix à valider (question Q3) : un seuil `< x` compte pour **0** dans les totaux. L'écart maximal est x grammes pour 100 g, soit au plus quelques dixièmes de gramme sur une portion, et un compte à zéro ne surestime jamais l'apport.

### 3.4 Convention glucides et fibres

- Ciqual : les **glucides excluent les fibres** (consigne §4.3). Étiquetage européen et Open Food Facts : les glucides déclarés sont aussi hors fibres (Nutella : 57,5 g de glucides, 0 g de fibres dans les données OFF). **Les deux sources sont donc cohérentes** : Kcalvi stocke `carbs` = glucides hors fibres, `fiber` à part.
- Conséquence : aucun « glucide net » à calculer, et le champ `carbs` d'un aliment saisi à la main (valeur lue sur une étiquette européenne) suit déjà la même convention.
- Contrôle de cohérence énergie (utile pour OFF, section 9) : `kcal ≈ 4 × protéines + 4 × glucides + 9 × lipides + 2 × fibres (+ 7 × alcool)`.
- **HealthKit** : interdit d'écrire avant d'avoir relu la définition de `dietaryCarbohydrates` dans la documentation Apple et décidé si on y envoie glucides + fibres ou glucides seuls. Hors périmètre actuel.

### 3.5 Énergie calculée (décision Q11, option b)

Quand Ciqual ne fournit pas l'énergie en kcal, `ReferenceEnergy.calculatedKcal` (module `Domain`) la recalcule avec les facteurs de l'étiquetage européen :

`kcal = 4 x protéines + 4 x glucides + 9 x lipides + 2 x fibres + 7 x alcool`, arrondie au dixième.

- Protéines, glucides, lipides **et alcool** doivent tous être connus (une trace ou un seuil compte pour 0). Sinon aucun calcul : l'aliment reste sans énergie et il est exclu de la recherche.
- Une fibre manquante compte pour 0. Les polyols (2,4 kcal/g) sont ignorés.
- L'alcool (constituant 60000) n'est lu **qu'au moment du build**, pour ce calcul. Il n'est pas stocké : le fichier embarqué reste à dix constituants (Q7).
- Le résultat est stocké avec le qualificatif `calculated` ; la fiche de vérification affiche « énergie calculée » ; la copie vers `Food` ne garde que le nombre.

## 4. Schéma de la base embarquée

Fichier `ciqual.sqlite`, généré par un outil, **versionné et commité**, ouvert en lecture seule. Réglages au build : `PRAGMA journal_mode = DELETE` puis `VACUUM`, pour qu'aucun fichier `-wal` ne soit nécessaire dans un bundle en lecture seule ; `PRAGMA user_version` = version du schéma.

```sql
CREATE TABLE reference_meta (
  key   TEXT PRIMARY KEY,   -- dataset_name, dataset_edition (2025), dataset_date, build_date, schema_version
  value TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE food_group (
  code    TEXT PRIMARY KEY,
  name_fr TEXT NOT NULL,
  parent  TEXT REFERENCES food_group(code)
) WITHOUT ROWID;

CREATE TABLE food (
  id         INTEGER PRIMARY KEY,
  source     TEXT NOT NULL DEFAULT 'ciqual',   -- 'off' est réservé à la base utilisateur, jamais ici
  source_id  TEXT NOT NULL,
  name_fr    TEXT NOT NULL,
  name_norm  TEXT NOT NULL,
  group_code TEXT REFERENCES food_group(code),
  popularity INTEGER NOT NULL DEFAULT 0,       -- 0 à 100, section 6.3
  UNIQUE (source, source_id)
);

CREATE TABLE nutrient (
  key  TEXT PRIMARY KEY,      -- 'energy_kcal', 'protein', ...
  code TEXT NOT NULL,         -- code Ciqual d'origine
  unit TEXT NOT NULL          -- 'kcal', 'kJ', 'g'
) WITHOUT ROWID;

CREATE TABLE food_nutrient (
  food_id   INTEGER NOT NULL REFERENCES food(id),
  nutrient  TEXT    NOT NULL REFERENCES nutrient(key),
  value     REAL,                                   -- NULL si trace ou manquant
  qualifier TEXT NOT NULL CHECK (qualifier IN ('measured','trace','lessThan','missing','calculated')),
  PRIMARY KEY (food_id, nutrient)
) WITHOUT ROWID;

CREATE TABLE food_alias (
  id         INTEGER PRIMARY KEY,
  food_id    INTEGER NOT NULL REFERENCES food(id),
  alias      TEXT NOT NULL,
  alias_norm TEXT NOT NULL
);
CREATE INDEX food_alias_food ON food_alias(food_id);

CREATE TABLE food_portion (
  id      INTEGER PRIMARY KEY,
  food_id INTEGER NOT NULL REFERENCES food(id),
  label   TEXT NOT NULL,          -- 'une tranche', 'une cuillère à soupe'
  grams   REAL NOT NULL CHECK (grams > 0),
  is_default INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX food_portion_food ON food_portion(food_id);

-- Un document de recherche par aliment : nom + tous les alias, déjà normalisés.
CREATE TABLE food_search_doc (
  food_id    INTEGER PRIMARY KEY REFERENCES food(id),
  name_norm  TEXT NOT NULL,
  alias_norm TEXT NOT NULL
);

CREATE VIRTUAL TABLE food_fts USING fts5(
  name_norm, alias_norm,
  content='food_search_doc', content_rowid='food_id',
  tokenize='unicode61 remove_diacritics 2',
  prefix='2 3 4'
);
```

Notes :

- Les valeurs sont **par 100 g** de partie comestible. Les liquides en ml sont rares dans Ciqual : on les traite à la copie (voir 7.2), pas dans le schéma.
- `food_fts` est un FTS5 à contenu externe sur `food_search_doc` (un seul contenu source, car FTS5 ne sait pas indexer deux tables). Comme la base est immuable à l'exécution, aucun trigger de synchronisation n'est nécessaire : l'outil de build remplit la table puis lance `INSERT INTO food_fts(food_fts) VALUES('rebuild')`.
- `source = 'off'` n'apparaît jamais dans cette base : les produits OFF scannés vivent dans la base utilisateur (section 9).

## 5. Architecture Swift

### 5.1 Pourquoi GRDB (réponse à la question 2)

| Option | Verdict |
|---|---|
| **GRDB.swift** (SQLite, SPM) | **Retenu.** Utilise le SQLite du système (FTS5 inclus sur les plateformes Apple), ouverture en lecture seule documentée pour un fichier du bundle (`Configuration.readonly = true`), accès asynchrone compatible Swift 6 (`read` async, valeurs `Sendable`), erreurs typées, API FTS5 de première classe. Maintenu, très utilisé, une seule dépendance tierce. |
| Module système `SQLite3` (C) à la main | Zéro dépendance, faisable pour 4 requêtes, mais on réécrit soi-même la gestion de la concurrence, des statements et des erreurs. À réserver si on veut refuser toute dépendance. |
| Second `ModelContainer` SwiftData | **Écarté** : pas de FTS5, pas de requête de pertinence, pas d'index plein texte ; `localizedStandardContains` ne classe rien. |

Comme la base est **immuable**, on n'utilise pas `ValueObservation` ni `DatabasePool` : une `DatabaseQueue` en lecture seule suffit. Le coût principal est l'ouverture du fichier : l'ouvrir paresseusement à la première recherche, hors du `@MainActor`.

### 5.2 Découpage des modules

```
Packages/Domain        (existant, pur Swift)
  + FoodTextNormalizer       minuscules, diacritiques, pluriels simples, mots vides
  + ReferenceFood            valeur : id, source, sourceID, nom, groupe, nutriments, portions
  + NutrientValue            valeur : value?, qualifier (measured | trace | lessThan | missing)
  + DomainError cases        referenceUnavailable, referenceCorrupt

Packages/Reference     (NOUVEAU, dépend de Domain et GRDB)
  ReferenceDatabase          ouvre ciqual.sqlite (resource du package, lecture seule)
  FoodReferenceRepository    search(_:limit:) async, find(id:), portions(foodID:)
  Resources/ciqual.sqlite

Packages/Persistence   (existant, inchangé : aucune dépendance vers Reference)

Tools/BuildReferenceDB (NOUVEAU, exécutable Swift macOS, dépend de Domain et GRDB)
  XML Ciqual -> ciqual.sqlite + rapport de conversion
```

Utilisation de l'outil : `cd Tools/BuildReferenceDB && swift run -c release build-reference-db <dossier des XML Ciqual> <sortie.sqlite>` (environ 30 secondes). Il écrit aussi `<sortie>.sqlite.report.md`. Il refuse de produire une base si une valeur a un format inconnu, si un code de constituant a disparu ou changé d'unité, si les fichiers viennent d'éditions différentes ou si une ligne de composition vise un aliment inconnu.

Pourquoi un exécutable Swift et non un script Python : **le même `FoodTextNormalizer` sert au build et à l'exécution**. Une normalisation dupliquée dans deux langages finit par diverger, et la recherche casse en silence.

`Packages/Persistence` ne dépend pas de `Reference` : c'est l'application (couche `App/`) qui orchestre « chercher dans la référence, copier dans la bibliothèque ». Les deux bases ne se parlent jamais.

Le script `scripts/test.sh` doit lancer `swift test` pour les deux nouveaux packages.

## 6. Recherche par nom

### 6.1 Normalisation (identique à l'indexation et à la requête)

1. Minuscules, `œ` vers `oe`, `æ` vers `ae`, apostrophes et ponctuation vers espace.
2. Diacritiques : retirés par le tokenizer FTS5 (`remove_diacritics 2`) ; `FoodTextNormalizer` les retire aussi, pour que les comparaisons en Swift soient identiques.
3. Pluriels simples : retrait d'un `s` ou `x` final sur les mots d'au moins 4 lettres. Appliqué des **deux côtés**, donc un faux ami (« pois » devient « poi ») reste cohérent.
4. Mots vides sans valeur discriminante : `de, du, des, d, la, le, les, l, au, aux, a, et, en, ou, avec, sans` (liste à calibrer sur les échecs). Exception : `sans` est conservé quand il suit un mot, car « sans sel » est discriminant dans Ciqual.
5. Retrait des nombres et unités saisis avec le nom (« 2 oeufs » vers « oeuf ») : à faire seulement dans la saisie en langage naturel (V2). Dans la recherche simple, l'utilisateur tape un nom.

### 6.2 Requête FTS5

- Tous les mots sont requis (AND), le **dernier mot est un préfixe** (`blanc poulet*`), pour une saisie incrémentale.
- Les mots de la requête sont toujours échappés comme chaînes FTS5 (guillemets), jamais concaténés bruts : une requête utilisateur ne doit pas pouvoir injecter la syntaxe FTS5 (`"`, `*`, `NEAR`, `-`).
- L'ordre des mots est indifférent : « blanc de poulet » et « poulet blanc » retrouvent « Poulet, blanc, cuit ».
- Si zéro résultat avec AND : repli en OR limité aux mots les plus rares, résultats marqués « approximatifs » (à valider en test, sinon supprimé).

### 6.3 Classement

Implémenté dans `Packages/Reference/Sources/Reference/SearchRanking.swift` (poids regroupés dans `SearchRanking.Weight`). Tous les aliments retenus par FTS5 sont classés en Swift (quelques centaines au plus), puis les `limit` meilleurs sont lus avec leurs constituants. Score, en points :

| Critère | Points |
|---|---|
| Libellé égal à la requête normalisée | +1000 |
| Le nom de base du libellé (son premier mot : « Riz » dans « Riz blanc, cuit ») est un des mots tapés | +200, et +100 de plus si c'est le premier mot tapé |
| Entrée « (aliment moyen) » dont le nom de base correspond | +50 |
| Par mot tapé trouvé dans le premier segment du libellé (avant la première virgule) | +60 |
| Le premier segment commence par les mots tapés, dans l'ordre | +100 |
| Mot tapé avec son accent et présent tel quel dans le libellé (« pâtes » contre « pâté ») | +150 par mot |
| Par mot en trop dans le libellé | -8 |
| Par virgule dans le libellé | -6 |
| `popularity` (0 à 100, section 6.4) | +1,5 par point |
| Alias égal aux mots tapés, accents compris (« pâtes » tapé, « pâtes » listé) | +900 |
| Alias égal aux mots tapés une fois accents et pluriels repliés (« pates » pour « pâtes ») ; refusé si le mot tapé porte un accent que l'alias n'a pas (« pâté ») | +400 |
| Le nom de base est le mot tapé entier, pas seulement son préfixe (« lait » contre « laitue ») | +60 |
| Pertinence `bm25` de FTS5 | en appoint |

Égalité : libellé le plus court, puis identifiant. Résultat prouvé par des tests (`riz` donne « Riz blanc, cru » avant « Son de riz », « blanc de poulet » donne « Poulet blanc... » avant « Jambon de poulet... », « pâtes » donne des pâtes et non du pâté).

Côté application, les **récents et favoris de l'utilisateur** remontent avant la référence : la bibliothèque personnelle reste la première section, la référence la seconde. Ce classement-là vit dans l'application.

**Cas faibles du prototype, résolus à l'étape 6** par les alias et la popularité (tests sur la vraie base) : « pomme », « beurre », « pates », « farine », « crème fraîche », « lait ». Un préfixe d'alias ne rapporte rien : le libellé répond déjà à ce qui est tapé (sinon l'alias « laitue » ferait passer la laitue avant le lait).

### 6.4 Données saisies à la main

Dossier versionné `Tools/BuildReferenceDB/curation/`, lu par le builder (troisième argument) :

| Fichier | Colonnes | Rôle |
|---|---|---|
| `aliases.csv` | `code;name;alias` | mots que les gens tapent et que le libellé Ciqual ne contient pas (« blanc de poulet », « crème fraîche ») |
| `portions.csv` | `code;name;label;grams;default` | portions rapides ; la première ligne d'un aliment est sa portion par défaut |
| `popularity.csv` | `code;name;popularity` | 0 à 100, ajouté au score (1,5 point par unité) |

Chaque ligne répète le **nom Ciqual exact** de son code : le build échoue si le code est inconnu, exclu faute d'énergie, ou si le nom ne correspond pas. Un code faux ne peut donc pas attacher une portion à un autre aliment. Le build refuse aussi les doublons, une portion par défaut en double, des grammes nuls ou une popularité hors de 0 à 100.

État de l'étape 6 : 146 aliments courants, 292 alias, 170 portions (plus que les ~200 alias et ~100 portions prévus pour les aliments, car chaque aliment a souvent deux portions). Les poids des portions sont des valeurs usuelles saisies, pas des données Ciqual. Enrichissement ensuite par les échecs mesurés (étape 8 et liste des recherches sans résultat).

**Instrumentation des recherches sans résultat : stockée localement uniquement** (entité `EmptySearchModel` de la base utilisateur, `SchemaV2` avec migration légère, jamais envoyée). Une recherche est comptée quand elle reste sans résultat 2 secondes (ni Ciqual, ni bibliothèque, ni recettes) : une saisie en cours n'est jamais comptée. On ne garde que le texte normalisé, le nombre et les dates de première et dernière occurrence. `EmptySearch.csv` produit le fichier d'export. L'app n'a ni compte ni serveur ; le propriétaire exporte la liste depuis son propre appareil pour enrichir les alias. Un envoi automatique serait une décision de confidentialité à part (Q9).

### 6.5 Cas d'échec identifiés

| Cas | Exemple | Traitement |
|---|---|---|
| Nom d'usage différent du libellé Ciqual | « blanc de poulet », « café noir » | alias |
| Cru ou cuit non précisé | « riz », « poulet » | tout afficher avec le libellé complet, cuit et cru côte à côte ; règle de préférence à trancher (Q4) |
| Produit de marque | « Nutella », « Big Mac » | hors Ciqual : scan OFF, ou création manuelle |
| Spécialités belges | « pistolet », « stoemp », « carbonnade », « speculoos » | couverture partielle de Ciqual : mesurer, puis alias ou création manuelle |
| Plats composés de restaurant | « pad thaï » | probablement absent : création manuelle |
| Faute de frappe | « pouelt » | pas de tolérance en phase 1 (Q10) ; piste : table de trigrammes ou distance d'édition en phase 2 |
| Mots néerlandais ou anglais | « kip », « chicken » | hors périmètre (français seul, AGENTS.md) |
| Quantité dans le texte | « 2 oeufs » | saisie en langage naturel, V2 |
| Pluriel irrégulier | « oeufs » contre « oeuf », « travaux » | règle simple + alias |
| Libellé Ciqual très long | « Pain de campagne ou pain bis, ... » | classement par généricité |

### 6.6 Ce que le prototype a montré (40 requêtes sur le vrai fichier)

Prototype jetable : FTS5, normalisation de 6.1, classement `bm25` plus la longueur du libellé, sans alias ni popularité.

- **Bon** : « blanc de poulet », « riz cuit », « oeuf » et « œufs », « carotte », « camembert », « steak haché », « lentilles », « huile d'olive », « thon », « café », « jambon » donnent un bon premier résultat ou un résultat acceptable.
- **Mauvais classement sur les mots génériques** : « riz » renvoie « Son de riz », « pomme » renvoie « Pomme, sèche », « lait » renvoie « Lait de coco », « fromage » renvoie « Fromage de tête », « pomme de terre » renvoie « Fécule de pomme de terre », « beurre » renvoie « Huile de beurre ». **La longueur et `bm25` ne suffisent pas** : sans `popularity` et sans alias, les 50 aliments courants ne seront pas premiers. Cela confirme que le classement de 6.3 et les alias de 6.4 sont indispensables, pas optionnels.
- **Collision de normalisation** : « pâtes » donne « Pâté breton » en premier. Le retrait des diacritiques et du `s` final transforme « pâtes » en « pate » et « pâté » en « pate ». À traiter : règle d'exception (« pate » reste distinct de « pâtes » via un alias explicite et un bonus de correspondance exacte du libellé accentué), à tester dans la suite du Sprint 9.
- **Aucun résultat** : « pistolet », « stoemp », « carbonnade », « nutella » et « skyr » (marques et spécialités belges, comme prévu en 6.5).
- **Utile** : Ciqual contient des entrées « (aliment moyen) » (« Pizza (aliment moyen) », « Muesli (aliment moyen) »). Ce sont des moyennes génériques : à favoriser dans `popularity` pour les mots simples.
- Les variantes à libellé très long (« Sandwich baguette, camembert beurre... » pour « baguette ») polluent les résultats : la généricité du libellé (peu de virgules) doit peser plus que la pertinence brute.

## 7. Copie vers la bibliothèque utilisateur (décision D4)

### 7.1 Flux

```
Ajout au repas, recherche
  ├─ section « Mes aliments »   (SwiftData, existant)
  └─ section « Base Ciqual »    (Reference, GRDB)
         │ l'utilisateur choisit un résultat
         ▼
   Fiche de vérification (valeurs pour 100 g, portions)
         │ valider
         ▼
   Copie : ReferenceFood -> Food (SwiftData), source = "ciqual:<source_id>"
         ▼
   Entrée de journal créée depuis ce Food, comme aujourd'hui (RM16 : valeurs figées)
```

Un second ajout du même aliment **réutilise** le `Food` existant (recherche par `source == "ciqual:<code>"`), il ne crée pas de doublon.

### 7.2 Règles de copie

| Champ `Food` | Valeur |
|---|---|
| `name` | libellé Ciqual |
| `referenceQuantity` / `referenceUnit` | 100 / « g » |
| `nutrition` (kcal, protéines, glucides, lipides) | valeur utilisée (3.3) ; une valeur manquante devient 0 et la fiche l'indique (Q2 pour l'énergie) |
| `fiber`, `sugar` | valeur ou nil si manquante |
| `category` | libellé du groupe |
| `source` | `ciqual:<source_id>` (champ existant, **aucune migration SwiftData nécessaire**) |
| `portions` | copie de `food_portion` (grammes) |
| `isFavorite`, `isArchived` | faux |

### 7.3 Ce que ça change par rapport aux consignes (§10)

La consigne prévoit une migration qui remappe les références utilisateur quand un code Ciqual disparaît. **Avec la copie, ce besoin disparaît** : l'historique et la bibliothèque ne contiennent que des valeurs, jamais un pointeur vers la référence. La mise à jour annuelle de Ciqual se réduit à : remplacer `ciqual.sqlite`, afficher la nouvelle édition dans « Sources de données ». Les aliments déjà copiés gardent leurs valeurs (comportement voulu, RM16). Une fonction « mettre à jour depuis Ciqual » reste possible plus tard grâce à `source`.

Contrepartie assumée : la bibliothèque se remplit au fil des choix (Q1). Le champ `source` permet de les distinguer des aliments créés à la main.

## 8. Couverture estimée

**Mesures sur le fichier réel** :

- 3 484 aliments, dont **3 341 avec une énergie en kcal exploitable** et **143 sans énergie** (4,1 %).
- Parmi les 143 sans énergie, **59** ont protéines, glucides, lipides **et alcool** renseignés (la formule de 3.5 exige ces quatre valeurs) ; **84** sont exclus. Trois autres aliments auraient eu les trois macros mais pas l'alcool : sans cette exigence, un alcool fort ou un pastis sortirait à environ 0 à 2 kcal. Aucun n'a d'énergie alternative (colonnes 332 et 333 absentes aussi).
- Les 143 comprennent des aliments courants : « Fromage type feta, au lait de brebis 100 % », « Riz blanc, précuit, cuit, sans sel ajouté », « Boeuf, jarret cru », « Oeuf au jambon en gelée ». Appliquer Q2 telle quelle les ferait disparaître de la recherche : c'est pourquoi la décision Q11 (option b) recalcule l'énergie des 59.
- 60 aliments ont une énergie de 0 ou « traces » (sel, eaux) : ils restent trouvables.
- Valeurs manquantes par constituant (tirets sur 3 484 aliments) : sucres 223, graisses saturées 248, sel 190, eau 545, glucides 70, fibres 70, protéines 29, lipides 20. Les macros principales sont donc rarement absentes, mais **l'eau et les sucres le sont souvent** : ces champs ne doivent jamais être obligatoires dans l'app.

**Estimation qualitative de la couverture par type d'aliment** (confirmée par le prototype de 6.6 : forte sur le générique, nulle sur les marques et les spécialités belges) :

| Type d'aliment saisi | Couverture Ciqual |
|---|---|
| Aliments bruts courants (fruits, légumes, viandes, poissons, œufs, laitages, féculents) | forte |
| Produits transformés génériques (pain, fromages, charcuteries, biscuits, céréales) | bonne, sans la marque |
| Plats cuisinés génériques (lasagnes, pizza, quiche) | bonne (entrées « aliment moyen » et préemballées) |
| Produits de marque précis (« Nutella ») | nulle : scan OFF ou création manuelle |
| Spécialités belges (« stoemp », « carbonnade », « pistolet ») | absentes de cet échantillon |

Hypothèse de travail (mesurée depuis : 85 % en première position sur 200 saisies réelles, voir plus bas) : entre 70 et 85 % de ce qu'un utilisateur francophone saisit au quotidien, une fois les alias en place.

**Protocole de mesure** (étape 8 du plan) : corpus de 200 saisies réelles (aliments déjà créés par le propriétaire, puis entrées de journal), recherche sur chacune, noter : bon résultat en première position, dans les 5 premiers, absent. Seuils proposés : 80 % en première position pour les 50 aliments les plus courants (critère d'acceptation : 100 %), 90 % dans les 5 premiers sur l'ensemble.

**Résultat de la mesure (30 décembre 2026, 200 saisies du propriétaire, base 2025_11_03 avec la curation de l'étape 6).** Le fichier n'est pas versionné (journal alimentaire personnel).

| | Première position | Dans les 5 premiers |
|---|---|---|
| Avant correction | 170 / 200 (85 %) | 173 / 200 (86,5 %) |
| Après 10 alias ajoutés | 180 / 200 (90 %) | 183 / 200 (91,5 %) |

Les chiffres « après » sont optimistes : les alias ont été choisis sur ce même corpus. **Le chiffre qui généralise est « avant » : 85 %.**

Les 30 échecs initiaux se répartissent ainsi :
- **10 marques** (Nutella, Boursin, Philadelphia, Babybel, Kiri, Danette, Actimel, Big Mac, Kinder Bueno, Oreo) : hors périmètre de Ciqual par décision D2, c'est le scan Open Food Facts ou la création manuelle. Sans elles, 170 / 190 (89 %) avant correction, 180 / 190 (95 %) après.
- **4 spécialités belges** (pistolet, filet américain, carbonnade flamande, stoemp) : absentes de Ciqual, création manuelle.
- **10 aliments présents sous un autre nom, corrigés par alias** : crêpe, omelette (premier résultat : omelette norvégienne), cerises (premier : acérola), chicon, maïs en boîte, kebab (premier : sauce kebab), sushi saumon, glace vanille, Coca zéro, bière blonde.
- **6 aliments absents de Ciqual** : skyr, edamame, granola (le muesli sert de substitut), pad thaï, poke bowl, barre protéinée. À nourrir par la création manuelle, et par le journal local des recherches sans résultat.

Seuils : 90 % dans les 5 premiers sur l'ensemble est atteint après correction (91,5 %), pas avant (86,5 %). Le critère « 100 % pour les 50 aliments les plus courants » est couvert par `AcceptanceTests` (50 sur 50). Les 10 corrections sont gardées par un test de non-régression.

## 9. Produits de marque : Open Food Facts (phase ultérieure, après Ciqual)

Portée : scan de code-barres uniquement. Vérifié par un appel réel (code-barres Nutella) : l'API v2 renvoie, avec `fields=` limité, `code`, `product_name`, `product_name_fr`, `brands`, `quantity`, `serving_size`, `nutrition_data_per`, `nutriments`. Clés nutritionnelles pour 100 g constatées : `energy-kcal_100g`, `energy-kj_100g`, `proteins_100g`, `carbohydrates_100g`, `fat_100g`, `fiber_100g`, `sugars_100g`, `salt_100g`, `saturated-fat_100g`. L'objet renvoie aussi un bloc `nutriments_estimated` (valeurs estimées par OFF) : **ne jamais l'utiliser**, seul `nutriments` compte.

- `GET https://world.openfoodfacts.org/api/v2/product/{code}?fields=code,product_name,product_name_fr,brands,quantity,serving_size,nutrition_data_per,nutriments` avec le `User-Agent` de la section 2.2, délai d'attente court, aucune image demandée.
- Validation de cohérence (3.4) : si l'écart entre l'énergie déclarée et l'énergie recalculée dépasse une tolérance (à calibrer, par exemple 20 %), ou si une macro dépasse 100 g, ou si l'énergie est absente, le produit est marqué **douteux** et l'utilisateur confirme ou corrige avant l'enregistrement.
- Le produit validé est copié dans la bibliothèque utilisateur (même mécanique que Ciqual, `source = "off:<code-barres>"`, `barcode` renseigné) : le second scan est hors ligne, sans cache réseau dédié.
- Produit inconnu : parcours des specs §41.2, « Créer un aliment » avec le code-barres associé.

## 10. Poids du fichier et du bundle

**Mesuré** avec l'outil `Tools/BuildReferenceDB` sur l'édition 2025_11_03 (schéma complet de la section 4, sans alias ni portions) : **3 400 aliments, 10 constituants, 76 groupes, index FTS5 avec préfixes 2, 3 et 4 : 1,88 Mio** après `VACUUM`. Les alias (quelques milliers de lignes) et les portions ajouteront moins de 0,1 Mo. Cible : **environ 2 Mo**.

Pour comparaison, le jeu complet compte 257 816 lignes de composition (74 constituants) : de l'ordre de 5 à 8 Mo, non retenu.

Dans l'IPA téléchargée, le fichier est compressé (gain attendu de 50 % ou plus) : **l'impact sur la taille de l'app est de l'ordre de 1 Mo**. La recherche sous 50 ms n'est pas un risque sur 3,3 k lignes avec FTS5 ; le coût à surveiller est la première ouverture du fichier.

## 11. Mise à jour et versionnement

- `reference_meta` porte l'édition, la date des données et la version du schéma ; l'app lit ces trois valeurs au démarrage de la référence et refuse un schéma plus récent que celui qu'elle connaît (`DomainError.referenceCorrupt`).
- Mise à jour annuelle : relancer `Tools/BuildReferenceDB` sur la nouvelle édition, relire le rapport de conversion (aliments ajoutés, retirés, constituants ayant changé de code), conserver `aliases.csv` et adapter les codes disparus, commiter le nouveau fichier, publier l'app.
- Ne jamais écrire dans `ciqual.sqlite` depuis l'app. Les données utilisateur restent dans le magasin SwiftData.

## 12. Impact sur les specs et la feuille de route

| Document | Changement à faire (après validation) |
|---|---|
| `specs/Kcalvi_Specifications_Produit_v1.0.md` §5, §41.1 | « Base alimentaire externe » : décision prise, Ciqual embarquée et locale (pas de réseau) ; « fonctionner hors ligne, sans API externe » reste vrai pour le MVP |
| `specs/Kcalvi_Specifications_Produit_v1.0.md` §53 à 56 | Point ouvert sur l'IA ajouté (section 13) : **fait** |
| `specs/SPRINTS.MD` | Nouveau sprint « Base Ciqual », avant la V1.1 |
| `tasks/roadmap-v1.1.md` section B | Retirer « Open Food Facts : recherche en ligne » (la recherche par nom n'est plus prévue), garder « Scanner de code-barres » et y rattacher OFF |
| `AGENTS.md` | Architecture : packages `Reference` et outil `Tools/BuildReferenceDB`, règle « jamais de mélange des deux bases » |
| Fiche de confidentialité | Inchangée tant qu'il n'y a pas de scan (Ciqual est 100 % local) |

Découpage proposé du sprint (tranches verticales, tailles de la feuille de route) :

1. **Outil de conversion et jeu de tests de parsing** (virgule, `-`, traces, seuils, format inconnu) : M à L.
2. **Package `Reference`** : ouverture, recherche FTS5, tests sur un fichier réduit : M.
3. **Normaliseur dans `Domain`** + liste de mots vides + tests : S.
4. **Écran de recherche : section Ciqual, fiche de vérification, copie** + tests d'interface (règle des leçons : chaque contrôle tapé par un test) : L.
5. **Alias (200 aliments) et portions (les plus courants)**, saisie manuelle : M, à répartir dans le temps.
6. **Écran « Sources de données »** (crédits, section 2) : S.
7. **Mesure de couverture** (section 8) et seuils : S.

## 13. Point ouvert : IA et valeurs nutritionnelles (V2, hors périmètre)

Le propriétaire a demandé de garder les deux propositions dans les specs (ajoutées entre les §54 et §55 du document produit) :

- **Proposition A, « le modèle identifie, Ciqual chiffre ».** Le modèle ne renvoie qu'une structure (libellé, quantité, unité) ; chaque libellé passe par la recherche de la section 6 ; aucune valeur nutritionnelle ne vient du modèle. Cohérent avec la consigne, vérifiable, mais limité aux aliments présents dans la référence.
- **Proposition B, « estimation IA explicite ».** Telle que décrite aux specs actuelles (RM-AI01 et RM-AI02) : le fournisseur propose des kcal et macros, toujours présentés comme estimations, validées par l'utilisateur. Couvre les plats composés et la photo, mais contredit D3.

Décision remise à la V2. Photo et voix restent des idées conservées, sans analyse.

## 14. Décisions du propriétaire (29 décembre 2026)

Les dix questions fermées ont reçu la réponse recommandée.

| # | Décision |
|---|---|
| Q1 | Un aliment Ciqual choisi est copié automatiquement dans « Mes aliments » après la fiche de vérification. |
| Q2 | Un aliment dont l'énergie est **absente** de la source (qualificatif `missing`) est exclu de la recherche et listé dans le rapport de build. Un aliment à 0 kcal **mesuré** (eau, café) reste trouvable : le qualificatif fait la différence. |
| Q3 | `traces` et `< x` comptent pour 0 dans les calculs, le qualificatif reste affiché dans la fiche. |
| Q4 | Cru et cuit sont affichés côte à côte avec le libellé complet, sans règle de préférence. |
| Q5 | Ciqual est livré sans le scan Open Food Facts, qui vient dans un second temps. |
| Q6 | « Glucides hors fibres » est la règle de l'app, saisie manuelle comprise. |
| Q7 | Dix constituants sont conservés dans le fichier embarqué. |
| Q8 | Les portions sont saisies à la main pour environ 100 aliments courants dans ce sprint. |
| Q9 | Les recherches sans résultat restent stockées localement, sans envoi. |
| Q10 | La tolérance aux fautes de frappe est repoussée après la première livraison. |
| Q2 (précisée par Q11) | Un aliment sans énergie dans la source n'est exclu que s'il ne peut pas être recalculé (Q11). |
| Q11 | **Option (b)** : les 59 aliments qui ont protéines, glucides, lipides et alcool voient leur énergie recalculée (qualificatif `calculated`, fiche « énergie calculée ») ; les 84 autres sont exclus. |

## 15. Critères d'acceptation et tests

- Les 50 aliments les plus courants (liste fixée dans un fichier de test) sont premiers au classement.
- Recherche sous 50 ms mesurée sur l'appareil le plus modeste dont on dispose, base complète ouverte (test de performance Swift Testing, seuil large en CI).
- Hors ligne complet : aucun appel réseau dans le parcours Ciqual (vérifiable : aucune dépendance réseau dans `Packages/Reference`).
- Aucun crash ni valeur erronée avec des constituants manquants, en traces ou en seuil (tests unitaires du parseur et de la copie, y compris `nil` pour les énergies et macros absentes).
- Parseur : cas atypiques couverts par des tests Swift Testing (virgule décimale, `traces`, `< 0,5`, `-`, valeur vide, format inconnu qui fait échouer le build).
- Requête utilisateur contenant `"`, `*`, `-`, `NEAR`, une chaîne vide, des accents, du majuscule : aucune erreur FTS5.
- Copie : un aliment copié reste identique après remplacement de `ciqual.sqlite` par une édition suivante (RM16).
- Les deux bases ne sont jamais ouvertes par le même module.
