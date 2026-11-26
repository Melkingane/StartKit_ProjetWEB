<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>La recette de papi</title>
    <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css">
    <link rel="stylesheet" href="/css/style.css?v=<?= filemtime(__DIR__ . '/../css/style.css') ?>">
    <style>
        #app { display: flex; height: 100vh; }
        #carte { flex: 1; border-right: 2px solid var(--encre); }
        .leaflet-tile-pane { filter: sepia(.2) saturate(.9); }  /* fond de carte vieilli, marqueurs intacts */
        aside { width: 320px; padding: 1.5rem 1.2rem; overflow-y: auto; }
        h1 a { text-decoration: none; }
        form { margin-top: 1.2rem; display: flex; flex-wrap: wrap; gap: .5rem; align-items: end; }
        form label { width: 100%; font-family: var(--machine); }
        form input { flex: 1; min-width: 0; }

        /* Inventaire : chaque objet est un petit ticket penché ; le sélectionné se redresse et passe en rose */
        .inventaire { list-style: none; padding: 0; display: flex; flex-wrap: wrap; gap: .6rem; }
        .inventaire button { display: flex; flex-direction: column; align-items: center; gap: .3rem; width: 130px; font-size: .8rem; border-style: dashed; }
        .inventaire li:nth-child(odd) button { transform: rotate(-2deg); }
        .inventaire li:nth-child(even) button { transform: rotate(2deg); }
        .inventaire button.selectionne { transform: none; border: 3px solid var(--rose); background: #FFFDF6; color: var(--encre); }
        .inventaire img { height: 32px; }
        .aide { font-size: .85rem; }

        /* Fenêtre d'accueil par-dessus la carte (z-index au-dessus des couches Leaflet) */
        .accueil { position: fixed; inset: 0; z-index: 2000; overflow-y: auto; background: rgba(29, 26, 22, .55); }
        .accueil main {
            max-width: 640px; margin: 2rem auto; padding: 2rem 1.5rem;
            background-color: var(--papier);
            background-image: radial-gradient(rgba(29, 26, 22, .08) 1px, transparent 1px);
            background-size: 6px 6px;
            box-shadow: 4px 6px 0 rgba(29, 26, 22, .35);
        }
        .accueil h1 { font-size: 3rem; }
        .accueil .note { margin: 2rem 0; }
        .accueil ol { line-height: 1.6; }
        .jouer { font-size: 1.3rem; padding: .6rem 1.6rem; transform: rotate(1deg); }
        .hall { font-family: var(--machine); padding-left: 1.5rem; }
        .hall li { border-bottom: 1px dashed var(--encre); padding: .3rem 0; }
        .hall b { float: right; }

        @media (max-width: 700px) {
            #app { flex-direction: column; }
            #carte { border-right: 0; border-bottom: 2px solid var(--encre); }
            aside { width: auto; height: 45vh; }
        }
    </style>
</head>
<body>
    <div id="app">
        <div id="carte"></div>
        <aside>
            <h1><a href="/">La recette de papi</a></h1>
            <div class="note" aria-live="polite">{{ message }}</div>

            <template v-if="fini">
                <h2>Score : {{ score }}</h2>
                <p class="aide">10 000 − {{ erreurs }} mauvais code(s) × 100 − le temps en secondes<span v-if="aTriche"> − 1 000 (triche)</span></p>
                <form v-if="!scoreEnregistre" @submit.prevent="enregistrerScore">
                    <label for="pseudo">Ton pseudo pour le Hall of fame :</label>
                    <input id="pseudo" v-model="pseudo" maxlength="30" required>
                    <button>Enregistrer</button>
                </form>
                <p v-else>Score enregistré ! <a href="/">Voir le Hall of fame</a> (nouvelle partie)</p>
            </template>

            <form v-if="objetCode" @submit.prevent="verifierCode">
                <label for="code">Code de {{ objetCode.nom }} :</label>
                <input id="code" v-model="codeSaisi" required autofocus>
                <button>Valider</button>
            </form>

            <p class="aide"><label><input type="checkbox" v-model="triche"> Tricher (afficher où sont les objets)</label></p>

            <h2>Inventaire</h2>
            <p class="aide" v-if="inventaire.length === 0">Vide.</p>
            <p class="aide" v-else>Clique sur un objet pour le sélectionner, puis sur l'objet bloqué de la carte.</p>
            <ul class="inventaire">
                <li v-for="objet in inventaire" :key="objet.id">
                    <button :class="{ selectionne: selection === objet.id }" @click="selectionner(objet)">
                        <img :src="objet.icone_url" alt="">
                        {{ objet.nom }}
                    </button>
                </li>
            </ul>
        </aside>

        <!-- Fenêtre d'accueil : histoire, règles, Hall of fame. « Jouer » la ferme et lance le chrono. -->
        <div class="accueil" v-if="!enCours">
            <main>
                <h1>La recette de papi</h1>
                <div class="note">
                    Le patron d'un pub irlandais part à la recherche de la recette de bière parfaite
                    de son arrière-grand-père. Une seule piste : une lettre laissée par papi, quelque part à Dublin.
                </div>

                <h2>Comment jouer</h2>
                <ol>
                    <li>Clique sur les objets de la carte. Zoome : certains n'apparaissent que de près.</li>
                    <li>Les objets récupérés vont dans ton inventaire.</li>
                    <li>Un objet bloqué s'ouvre avec le bon objet sélectionné dans l'inventaire, ou avec le bon code.</li>
                    <li>Lis bien les messages : ils contiennent les indices.</li>
                </ol>

                <p><button class="jouer" @click="jouer">Jouer</button></p>

                <h2>Hall of fame</h2>
                <p class="aide">Score = 10 000 − 1 par seconde de jeu − 100 par mauvais code − 1 000 si la triche a été utilisée.</p>
                <?php if (!$scores): ?>
                    <p>Aucun score pour l'instant. Sois le premier !</p>
                <?php else: ?>
                    <!-- v-pre : Vue n'interprète pas les pseudos ; htmlspecialchars : le HTML d'un pseudo reste du texte -->
                    <ol class="hall" v-pre>
                        <?php foreach ($scores as $s): ?>
                            <li><span><?= htmlspecialchars($s['pseudo']) ?></span> <b><?= $s['points'] ?></b></li>
                        <?php endforeach; ?>
                    </ol>
                <?php endif; ?>
            </main>
        </div>
    </div>

    <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
    <script src="https://unpkg.com/vue@3.5.13/dist/vue.global.prod.js"></script>
    <!-- ?v=date de modification : le navigateur recharge le fichier dès qu'il change -->
    <script src="/js/jeu.js?v=<?= filemtime(__DIR__ . '/../js/jeu.js') ?>"></script>
</body>
</html>
