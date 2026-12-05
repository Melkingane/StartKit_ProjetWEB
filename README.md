# La recette de papi — escape game géographique

Escape game sur carte web, pour le grand public.
Le patron d'un pub irlandais part à la recherche de la recette de bière parfaite de son arrière-grand-père.
L'enquête commence à Dublin et traverse l'Europe (Berlin, Bruxelles, Strasbourg, Haguenau) avant de finir à Paris.

Le joueur clique sur les objets de la carte, les ramasse dans son inventaire, s'en sert pour débloquer d'autres objets et trouve des codes.
Une case « Tricher » affiche une carte de chaleur des objets, et un Hall of fame classe les 10 meilleurs scores.

Projet ING2 (Géodata Paris), basé sur le [webaz-docker-starter-kit](https://github.com/iamvdo/webaz-docker-starter-kit).

## Installation / déploiement

Prérequis : Docker Desktop lancé.

```bash
git clone https://github.com/Melkingane/StartKit_ProjetWEB.git
cd StartKit_ProjetWEB
docker compose up -d
```

Au premier démarrage, PostgreSQL exécute `db/init.sql`, qui crée les tables et charge le scénario complet.

**GeoServer** (configuration de la heatmap) : copier le dossier `workspaces` exporté dans le conteneur, puis redémarrer GeoServer.

```bash
docker compose cp ./geoserver-workspaces/. geoserver:/opt/geoserver/data_dir/workspaces/
docker compose restart geoserver
```

| Service | Adresse | Identifiants |
|---|---|---|
| **Jeu** | http://localhost:1234 | — |
| API | http://localhost:1234/api/objets | — |
| pgAdmin | http://localhost:5050 | admin@admin.com / admin (serveur : host `db`, postgres / postgres) |
| GeoServer | http://localhost:8080/geoserver | admin / geoserver |

**Livrables du dépôt :**
- `db/init.sql` : structure de la base et données du scénario ;
- `db/backup.sql` : export SQL de la base (`pg_dump --inserts`), scores compris ;
- `geoserver-workspaces/` : dossier `workspaces` complet de GeoServer (store, couche, style).

## Organisation du code

| Fichier | Rôle |
|---|---|
| `db/init.sql` | Base de données : tables et scénario |
| `apache-php/src/index.php` | API (FlightPHP) et page d'accueil |
| `apache-php/src/views/jeu.php` | Page unique : carte, panneau de jeu, fenêtre d'accueil (règles et Hall of fame) |
| `apache-php/src/js/jeu.js` | Application Vue.js : carte Leaflet et logique du jeu |
| `apache-php/src/css/style.css` | Style commun |

## Base de données

PostgreSQL et PostGIS. Le modèle de la consigne est implémenté avec **une table par classe** : une table pour les attributs communs, et une table par sous-classe qui a des attributs propres, reliée à la première par son identifiant.

| Table | Classe du modèle | Contenu |
|---|---|---|
| `objet` | `Objet` (abstraite) | `nom`, `geom` (Point), `zoom_min`, icône, `depart`, plus `type`, `final` et `message` |
| `objet_code` | `ObjetCode` | `code` à 4 chiffres |
| `objet_bloque` | `ObjetBloqueParObjet` et `ObjetBloqueParCode` | `indice`, `id_libere`, et soit `id_debloquant`, soit `code` |
| `score` | — | `pseudo`, `points`, `date` |

**Choix et justifications :**
- **Position** : `geometry(Point, 4326)`. Coordonnées GPS (WGS84), le système qu'utilisent Leaflet et GeoServer.
- **Icône** : cinq colonnes simples (`icone_url`, `icone_largeur`, `icone_hauteur`, `ancre_x`, `ancre_y`) plutôt que des tableaux. C'est plus lisible en SQL, et chaque colonne correspond directement à une option de `L.icon`.
- **`ObjetRecuperable` n'a pas de table** : il n'a aucun attribut propre. La colonne `type = 'recuperable'` suffit.
- **Une seule table `objet_bloque`** pour les deux sortes d'objets bloqués. Dans le diagramme, `ObjetBloqueParCode` hérite de `ObjetBloqueParObjet` : les deux partagent l'indice et l'objet libéré.
  - Un objet bloqué par objet renseigne `id_debloquant`, l'objet à sélectionner dans l'inventaire.
  - Un objet bloqué par code renseigne `code`, la réponse attendue.
  - Une contrainte `CHECK` impose exactement l'un des deux.
- **`idBloque` du diagramme** : il est remplacé par deux colonnes explicites, `id_libere` (l'objet qui apparaît) et `id_debloquant` (l'objet qui ouvre). Un objet bloqué a besoin des deux informations.
- **`type`** dit à quelle sous-classe appartient l'objet. Le client s'en sert pour choisir l'action au clic.
- **Colonnes ajoutées au modèle** :
  - `final` marque l'objet qui termine la partie ;
  - `message` contient le texte narratif affiché au clic ou après un déblocage.

  Grâce à ces deux colonnes, **le scénario est entièrement dans la base**. Le code ne connaît aucun objet en dur : on modifie ou on enrichit le jeu sans toucher au code.
- **Codes** : `objet_code.code` est contraint à 4 chiffres. La réponse attendue par un objet bloqué par code est un texte, ce qui la laisse libre (ici `1984` et `1516`).
- **Clés étrangères** (`REFERENCES`) : un objet libéré ou débloquant doit exister.

## API (PHP, FlightPHP)

| Route | Rôle |
|---|---|
| `GET api/objets` | Objets visibles au départ (`depart = true`) |
| `GET api/objets/N` | L'objet d'identifiant N (404 s'il n'existe pas) |
| `GET api/scores` | Hall of fame : les 10 meilleurs scores |
| `POST api/scores` | Enregistre un score `{ "pseudo": "...", "points": 1234 }` |

**Choix et justifications :**
- **Connexion** : un objet PDO enregistré une seule fois avec `Flight::register('db', PDO::class, …)`, puis réutilisé avec `Flight::db()`.
- **Jointures** : une seule requête, `objet` avec `LEFT JOIN objet_code` et `LEFT JOIN objet_bloque`. Les champs qui ne concernent pas le type de l'objet valent `null`.
- **Champs de même nom** : `objet_code.code` et `objet_bloque.code` s'appellent pareil, donc le second est renommé `code_attendu` dans le `SELECT`. Les deux valeurs restent distinctes dans le JSON.
- **Géométrie** : renvoyée sous forme de deux nombres, `lon` et `lat`, avec `ST_X` et `ST_Y`. C'est le format le plus simple à utiliser côté client : `L.marker([objet.lat, objet.lon])`.
- **Encodage des nombres** :
  - PDO rend les entiers et les booléens PostgreSQL avec leur vrai type, donc `"id": 3` et `"depart": true`, et non `"3"` ou `"t"` ;
  - les décimaux arrivent en texte avec PHP 8.2, donc `lon` et `lat` sont convertis en `float` (fonction `typerObjet`) ;
  - les codes restent des chaînes, pour conserver un éventuel zéro initial (`"0042"`).
- **Sécurité** :
  - requêtes préparées (`prepare` puis `execute`), donc pas d'injection SQL ;
  - l'identifiant de `api/objets/N` est limité à des chiffres ;
  - `POST api/scores` vérifie que le pseudo fait 1 à 30 caractères et que les points sont un entier de 0 à 10 000, sinon il répond par une erreur 400.

## Interface web (Vue.js et Leaflet)

**Choix de Leaflet plutôt qu'OpenLayers :**
- Leaflet est léger et simple, et il a été vu en cours.
- `L.icon` correspond exactement à l'icône du modèle (url, taille, ancre).
- `L.tileLayer.wms` suffit pour afficher la heatmap de GeoServer.
- OpenLayers est plus complet (projections, édition, styles avancés), mais ce projet n'en a pas besoin.

Fond de carte : OpenStreetMap.

**Vue.js** (Options API, chargé par CDN) gère l'affichage du panneau : message, formulaire de code, inventaire, score, fenêtre d'accueil.
La carte est créée dans le hook `mounted`, une fois le HTML en place. La carte et les marqueurs ne sont pas placés dans `data()` : Leaflet n'a pas besoin d'être réactif.

**Les actions** sont toutes commentées dans `js/jeu.js`.

| Action | Méthode |
|---|---|
| Au chargement : `fetch` des objets de départ (`api/objets`) et du Hall of fame (`api/scores`) | `mounted` |
| Créer un marqueur (position, icône, clic) | `ajouterObjet` |
| Afficher ou cacher les marqueurs selon le zoom (`zoom_min`) | `majVisibilite` |
| Clic sur un objet, action selon son `type` | `cliquerObjet` |
| Récupérable : va dans l'inventaire, disparaît de la carte | `cliquerObjet` |
| Code : affiche le code | `cliquerObjet` |
| Bloqué par objet, avec le bon objet sélectionné : déblocage | `debloquer` |
| Bloqué par objet, sans le bon objet : appel API pour connaître l'objet bloquant, affichage de son nom et de l'indice | `cliquerObjet` |
| Bloqué par code : appel API pour obtenir l'objet et son indice, ouverture du formulaire | `cliquerObjet` |
| Vérification du code saisi | `verifierCode` |
| Déblocage : l'objet disparaît, l'objet libéré est demandé à l'API (`api/objets/N`) et ajouté à la carte | `debloquer` |
| Sélection d'un objet de l'inventaire | `selectionner` |
| Case « Tricher » : affiche ou masque la heatmap | `basculerTriche` |
| Fin de partie et calcul du score | `terminer` |
| Envoi du score à l'API | `enregistrerScore` |

Les objets de l'inventaire ne sont pas consommés : la lettre de papi sert deux fois dans le scénario.

**Hall of fame** : il est affiché dans la fenêtre d'accueil, dès le chargement de la page. Les pseudos sont affichés avec `{{ }}`, qui produit toujours du texte : un pseudo contenant du HTML n'est jamais interprété.

## GeoServer (heatmap)

- **Espace de travail** `escape`, **entrepôt** `postgis` (connexion à la base, hôte `db`), **couche** `escape:objet` (la table `objet`).
- **Style** `heatmap` (`geoserver-workspaces/escape/styles/heatmap.sld`) : style HeatMap de la consigne, adapté à la distance entre nos objets.
  - Le traitement `vec:Heatmap` transforme les points en carte de densité au moment du rendu.
  - Rayon de 40 pixels, pour rester visible à l'échelle de l'Europe.
  - Couleurs de l'interface : transparent, puis cyan, ambre et rose.
- **Dans le jeu**, la couche WMS (`L.tileLayer.wms`) est ajoutée à la carte quand la case « Tricher » est cochée, et retirée quand elle est décochée.
  - La heatmap montre **tous** les objets, y compris ceux qui ne sont pas encore débloqués.
  - Des petits défauts aux bords des tuiles peuvent apparaître, comme l'annonce la consigne.

## Score

```
score = 10 000 − 1 par seconde de jeu − 100 par mauvais code − 1 000 si la triche a été utilisée
(minimum 0, le plus haut gagne)
```

- Le chrono démarre au clic sur **Jouer** : le temps de lecture des règles n'est pas compté.
- **La rapidité** est récompensée par la perte d'un point par seconde.
- **Les mauvais codes** coûtent 100 points chacun, pour décourager l'essai au hasard.
- **La triche** coûte 1 000 points dès que la case a été cochée une seule fois, même si elle est décochée ensuite.
- À la fin, le joueur saisit son pseudo et le score est enregistré avec `POST api/scores`.

## Limites connues

- **Les codes attendus sont visibles dans les réponses de l'API.** La consigne fait vérifier le code côté client, et la case « Tricher » fait de toute façon partie du jeu.
- **Le score est calculé par le navigateur**, puis seulement contrôlé par l'API (bornes). Pour empêcher un faux score, il faudrait que le serveur suive toute la partie, ce qui dépasse le sujet.

## Solutions

Pour aller vite, cocher « Tricher ». Les coordonnées sont en WGS84 (latitude, longitude) ; « zoom » indique le zoom minimal pour voir l'objet.

| Étape | Lieu | Position | Zoom | Action | Résultat |
|---|---|---|---|---|---|
| 1 | Pub à Dublin (Temple Bar) | 53.34550, -6.26430 | 4 | Cliquer : récupérer la **lettre de papi** | Lettre dans l'inventaire |
| 2 | Contact à Berlin | 52.52190, 13.41320 | 11 | Cliquer : récupérer la **carte de visite du cousin** | Carte dans l'inventaire |
| 3 | Cousin à Bruxelles | 50.84670, 4.35170 | 12 | Sélectionner « Contact à Berlin », puis cliquer le cousin | L'homme sous la cathédrale apparaît |
| 4 | Homme sous la cathédrale (Strasbourg) | 48.58180, 7.75090 | 12 | Saisir le code **1984** (« Big Brother is watching you », Orwell) | Le carton d'invitation apparaît |
| 5 | Carton d'invitation (Strasbourg) | 48.58200, 7.75110 | 12 | Cliquer : le récupérer | Carton dans l'inventaire |
| 6 | Fête du houblon (Haguenau) | 48.81427, 7.78949 | 14 | Sélectionner « Carton d'invitation », puis cliquer la fête | Le billet du voleur apparaît |
| 7 | Billet du voleur (Haguenau) | 48.81447, 7.78969 | 14 | Cliquer : le récupérer | Billet dans l'inventaire |
| 8 | Le voleur (gare Marne-la-Vallée–Chessy) | 48.86980, 2.78260 | 14 | Sélectionner « Billet du voleur », puis cliquer le voleur | La carte chiffrée apparaît |
| 9 | Carte chiffrée (gare de Chessy) | 48.87000, 2.78280 | 14 | Cliquer : la récupérer | Carte dans l'inventaire |
| 10 | École Géodata Paris (Champs-sur-Marne) | 48.84100, 2.58730 | 15 | Sélectionner « Carte chiffrée », puis cliquer l'école | Le point du Marais apparaît |
| 11 | Point dans le Marais (Paris) | 48.85560, 2.36550 | 15 | Cliquer : lire le code **1516** | — |
| 12 | Tour Eiffel | 48.85840, 2.29450 | 15 | Sélectionner « Pub à Dublin (lettre de papi) », puis cliquer la tour | Le coffre de papi apparaît à Dublin |
| 13 | Coffre de papi (pub à Dublin) | 53.34560, -6.26420 | 8 | Saisir le code **1516** | Le Viaduc Café apparaît |
| 14 | Viaduc Café (av. Daumesnil, Paris 12e) | 48.84700, 2.37300 | 14 | Cliquer : **fin de partie** | Score et pseudo |

Objets visibles dès le départ : 1, 2, 3, 6, 8, 10 et 12. Les autres sont libérés au fil du jeu.

## Crédits

- Fond de carte : © contributeurs [OpenStreetMap](https://www.openstreetmap.org/copyright)
- Icônes : [Twemoji](https://github.com/jdecked/twemoji), licence CC-BY 4.0
- Bibliothèques : [Leaflet](https://leafletjs.com), [Vue.js](https://vuejs.org), [FlightPHP](https://flightphp.com)
