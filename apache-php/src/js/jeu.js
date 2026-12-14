const { createApp } = Vue;

createApp({
    data() {
        return {
            inventaire: [],
            selection: null,     // id de l'objet sélectionné dans l'inventaire
            message: 'Clique sur les objets de la carte. Zoome pour en découvrir d\'autres.',
            lecture: false,      // fenêtre centrale du message ouverte
            objetCode: null,     // objet dont le formulaire de code est ouvert
            codeSaisi: '',
            enCours: false,
            fini: false,
            triche: false,
            aTriche: false,      // pénalité si la triche a servi
            erreurs: 0,          // mauvais codes
            score: null,
            pseudo: '',
            scoreEnregistre: false,
            scores: [],          // Hall of fame
        };
    },

    // Création de la carte (hors de data() car elle n'a pas besoin d'être réactive)
    mounted() {
        this.carte = L.map('carte').setView([50, 5], 5);
        L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
            maxZoom: 19,
            attribution: '&copy; OpenStreetMap',
        }).addTo(this.carte);
        this.marqueurs = {};

        // Heatmap GeoServer, ajoutée seulement quand on triche
        this.heatmap = L.tileLayer.wms('http://localhost:8080/geoserver/escape/wms', {
            layers: 'escape:objet',
            format: 'image/png',
            transparent: true,
        });

        // Hall of fame
        fetch('/api/scores')
            .then(reponse => reponse.json())
            .then(scores => this.scores = scores);

        // Affiche ou cache les objets à chaque zoom
        this.carte.on('zoomend', () => this.majVisibilite());

        // Objets de départ
        fetch('/api/objets')
            .then(reponse => reponse.json())
            .then(objets => objets.forEach(objet => this.ajouterObjet(objet)));
    },

    methods: {
        // Bouton Jouer : ferme l'accueil et lance le chrono
        jouer() {
            this.enCours = true;
            this.debut = Date.now();
        },

        // Case tricher : affiche ou masque la heatmap
        basculerTriche() {
            if (this.triche) {
                this.heatmap.addTo(this.carte);
                this.aTriche = true;
            } else {
                this.heatmap.remove();
            }
        },

        // Crée le marqueur d'un objet avec son icône
        ajouterObjet(objet) {
            const icone = L.icon({
                iconUrl: objet.icone_url,
                iconSize: [objet.icone_largeur, objet.icone_hauteur],
                iconAnchor: [objet.ancre_x, objet.ancre_y],
            });
            const marqueur = L.marker([objet.lat, objet.lon], { icon: icone, title: objet.nom });
            marqueur.on('click', () => this.cliquerObjet(objet));
            this.marqueurs[objet.id] = { objet, marqueur };
            this.majVisibilite();
        },

        // Retire un objet de la carte
        retirerObjet(objet) {
            this.marqueurs[objet.id].marqueur.remove();
            delete this.marqueurs[objet.id];
        },

        // Affiche les objets dont le zoom minimal est atteint
        majVisibilite() {
            const zoom = this.carte.getZoom();
            for (const { objet, marqueur } of Object.values(this.marqueurs)) {
                if (zoom >= objet.zoom_min) marqueur.addTo(this.carte);
                else marqueur.remove();
            }
        },

        // Clic sur un objet : action selon son type
        cliquerObjet(objet) {
            this.objetCode = null;
            switch (objet.type) {
                // Récupérable : va dans l'inventaire, l'objet final termine la partie
                case 'recuperable':
                    this.retirerObjet(objet);
                    this.inventaire.push(objet);
                    this.message = objet.message ?? `Tu as récupéré : ${objet.nom}.`; this.lecture = true;
                    if (objet.final) this.terminer();
                    break;

                // Code : affiche le code
                case 'code':
                    this.message = `${objet.message ?? objet.nom} Code : ${objet.code}`; this.lecture = true;
                    break;

                // Bloqué par objet : s'ouvre avec le bon objet sélectionné, sinon indice
                case 'bloque_objet':
                    if (this.selection === objet.id_debloquant) {
                        this.selection = null;
                        this.debloquer(objet);
                    } else {
                        // Mauvais objet : on demande à l'API le nom de l'objet attendu
                        fetch(`/api/objets/${objet.id_debloquant}`)
                            .then(reponse => reponse.json())
                            .then(bloquant => {
                                this.message = `${objet.nom} est bloqué. Il te faut : ${bloquant.nom}. Indice : ${objet.indice}`; this.lecture = true;
                            });
                    }
                    break;

                // Bloqué par code : on demande l'objet à l'API puis on ouvre le formulaire
                case 'bloque_code':
                    fetch(`/api/objets/${objet.id}`)
                        .then(reponse => reponse.json())
                        .then(objetCode => {
                            this.objetCode = objetCode;
                            this.codeSaisi = '';
                            this.message = `${objetCode.nom} est verrouillé par un code. Indice : ${objetCode.indice}`; this.lecture = true;
                        });
                    break;
            }
        },

        // Vérifie le code saisi
        verifierCode() {
            if (this.codeSaisi.trim() === this.objetCode.code_attendu) {
                const objet = this.objetCode;
                this.objetCode = null;
                this.debloquer(objet);
            } else {
                this.erreurs++;
                this.message = `Mauvais code. Indice : ${this.objetCode.indice}`; this.lecture = true;
            }
        },

        // Débloque l'objet et ajoute l'objet libéré (demandé à l'API)
        debloquer(objet) {
            this.retirerObjet(objet);
            fetch(`/api/objets/${objet.id_libere}`)
                .then(reponse => reponse.json())
                .then(libere => {
                    this.ajouterObjet(libere);
                    this.message = objet.message ?? `${objet.nom} s'ouvre ! Un nouvel objet est apparu : ${libere.nom}.`; this.lecture = true;
                });
        },

        // Sélectionne ou désélectionne un objet de l'inventaire
        selectionner(objet) {
            this.selection = this.selection === objet.id ? null : objet.id;
        },

        // Fin de partie : score = 10000 - secondes - 100 par mauvais code - 1000 si triche (minimum 0)
        terminer() {
            const secondes = Math.round((Date.now() - this.debut) / 1000);
            this.score = Math.max(0, 10000 - secondes - 100 * this.erreurs - (this.aTriche ? 1000 : 0));
            this.fini = true;
            this.message += ` Bravo, tu as terminé la partie en ${Math.floor(secondes / 60)} min ${secondes % 60} s !`; this.lecture = true;
        },

        // Envoie le score à l'API
        enregistrerScore() {
            fetch('/api/scores', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ pseudo: this.pseudo, points: this.score }),
            }).then(reponse => {
                if (reponse.ok) this.scoreEnregistre = true;
                else { this.message = 'Le score n\'a pas pu être enregistré.'; this.lecture = true; }
            });
        },
    },
}).mount('#app');
