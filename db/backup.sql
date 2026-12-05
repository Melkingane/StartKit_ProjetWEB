--
-- PostgreSQL database dump
--

-- Dumped from database version 17.5 (Debian 17.5-1.pgdg110+1)
-- Dumped by pg_dump version 17.5 (Debian 17.5-1.pgdg110+1)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: tiger; Type: SCHEMA; Schema: -; Owner: postgres
--

CREATE SCHEMA tiger;


ALTER SCHEMA tiger OWNER TO postgres;

--
-- Name: tiger_data; Type: SCHEMA; Schema: -; Owner: postgres
--

CREATE SCHEMA tiger_data;


ALTER SCHEMA tiger_data OWNER TO postgres;

--
-- Name: topology; Type: SCHEMA; Schema: -; Owner: postgres
--

CREATE SCHEMA topology;


ALTER SCHEMA topology OWNER TO postgres;

--
-- Name: SCHEMA topology; Type: COMMENT; Schema: -; Owner: postgres
--

COMMENT ON SCHEMA topology IS 'PostGIS Topology schema';


--
-- Name: fuzzystrmatch; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS fuzzystrmatch WITH SCHEMA public;


--
-- Name: EXTENSION fuzzystrmatch; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION fuzzystrmatch IS 'determine similarities and distance between strings';


--
-- Name: postgis; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis WITH SCHEMA public;


--
-- Name: EXTENSION postgis; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION postgis IS 'PostGIS geometry and geography spatial types and functions';


--
-- Name: postgis_tiger_geocoder; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis_tiger_geocoder WITH SCHEMA tiger;


--
-- Name: EXTENSION postgis_tiger_geocoder; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION postgis_tiger_geocoder IS 'PostGIS tiger geocoder and reverse geocoder';


--
-- Name: postgis_topology; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis_topology WITH SCHEMA topology;


--
-- Name: EXTENSION postgis_topology; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION postgis_topology IS 'PostGIS topology spatial types and functions';


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: objet; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.objet (
    id integer NOT NULL,
    nom text NOT NULL,
    type text NOT NULL,
    geom public.geometry(Point,4326) NOT NULL,
    zoom_min integer DEFAULT 0 NOT NULL,
    icone_url text NOT NULL,
    icone_largeur integer NOT NULL,
    icone_hauteur integer NOT NULL,
    ancre_x integer NOT NULL,
    ancre_y integer NOT NULL,
    depart boolean DEFAULT false NOT NULL,
    final boolean DEFAULT false NOT NULL,
    message text,
    CONSTRAINT objet_type_check CHECK ((type = ANY (ARRAY['recuperable'::text, 'code'::text, 'bloque_objet'::text, 'bloque_code'::text])))
);


ALTER TABLE public.objet OWNER TO postgres;

--
-- Name: objet_bloque; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.objet_bloque (
    id_objet integer NOT NULL,
    indice text,
    id_libere integer NOT NULL,
    id_debloquant integer,
    code text,
    CONSTRAINT objet_bloque_check CHECK (((id_debloquant IS NULL) <> (code IS NULL)))
);


ALTER TABLE public.objet_bloque OWNER TO postgres;

--
-- Name: objet_code; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.objet_code (
    id_objet integer NOT NULL,
    code character(4) NOT NULL,
    CONSTRAINT objet_code_code_check CHECK ((code ~ '^[0-9]{4}$'::text))
);


ALTER TABLE public.objet_code OWNER TO postgres;

--
-- Name: objet_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.objet_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.objet_id_seq OWNER TO postgres;

--
-- Name: objet_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.objet_id_seq OWNED BY public.objet.id;


--
-- Name: score; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.score (
    id integer NOT NULL,
    pseudo text NOT NULL,
    points integer NOT NULL,
    date timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.score OWNER TO postgres;

--
-- Name: score_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.score_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.score_id_seq OWNER TO postgres;

--
-- Name: score_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.score_id_seq OWNED BY public.score.id;


--
-- Name: objet id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.objet ALTER COLUMN id SET DEFAULT nextval('public.objet_id_seq'::regclass);


--
-- Name: score id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.score ALTER COLUMN id SET DEFAULT nextval('public.score_id_seq'::regclass);


--
-- Data for Name: objet; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.objet VALUES (1, 'Pub à Dublin (lettre de papi)', 'recuperable', '0101000020E6100000CA54C1A8A40E19C04E62105839AC4A40', 4, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/2709.svg', 32, 32, 16, 16, true, false, 'Lettre de papi : « Rends-toi à la capitale du pays de la bière. » Un aigle est dessiné dessous. « Quand tout sera terminé, prends une photo de toi avec la tour Eiffel. »');
INSERT INTO public.objet VALUES (2, 'Contact à Berlin', 'recuperable', '0101000020E6100000166A4DF38ED32A4026E4839ECD424A40', 11, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f4c7.svg', 32, 32, 16, 16, true, false, '« N''importe quoi, la meilleure bière c''est en Belgique ! Mon cousin de Bruxelles a ce que tu cherches. » Il te tend la carte de visite de son cousin.');
INSERT INTO public.objet VALUES (3, 'Cousin à Bruxelles', 'bloque_objet', '0101000020E61000004703780B24681140F8C264AA606C4940', 12, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f9d4.svg', 32, 32, 16, 16, true, false, '« Ton carton d''invitation pour la fête du houblon ? Je l''ai confié à un ami, sous la cathédrale en choucroute. »');
INSERT INTO public.objet VALUES (4, 'Homme sous la cathédrale', 'bloque_code', '0101000020E6100000FE43FAEDEB001F400A68226C784A4840', 12, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/26ea.svg', 32, 32, 16, 16, false, false, '« Voici votre invitation. La fête, c''est à Haguenau. »');
INSERT INTO public.objet VALUES (5, 'Carton d''invitation', 'recuperable', '0101000020E6100000371AC05B20011F40D122DBF97E4A4840', 12, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f48c.svg', 32, 32, 16, 16, false, false, 'Carton d''invitation à la fête du houblon.');
INSERT INTO public.objet VALUES (6, 'Fête du houblon (Haguenau)', 'bloque_objet', '0101000020E61000007F130A1170281F40950ED6FF39684840', 14, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f37b.svg', 32, 32, 16, 16, true, false, 'Le code a été volé ! Le voleur « parlait de Mickey » et a laissé tomber son billet. Récupérez-le.');
INSERT INTO public.objet VALUES (7, 'Billet du voleur', 'recuperable', '0101000020E6100000B8E9CF7EA4281F405CC98E8D40684840', 14, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f3ab.svg', 32, 32, 16, 16, false, false, 'Billet de train Haguenau → Marne-la-Vallée–Chessy.');
INSERT INTO public.objet VALUES (8, 'Le voleur (gare Marne-la-Vallée–Chessy)', 'bloque_objet', '0101000020E6100000FBCBEEC9C3420640C8073D9B556F4840', 14, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f9b9.svg', 32, 32, 16, 16, true, false, 'Voleur intercepté ! Il a laissé tomber une carte chiffrée…');
INSERT INTO public.objet VALUES (9, 'Carte chiffrée', 'recuperable', '0101000020E61000006C787AA52C4306408FC2F5285C6F4840', 14, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f5fa.svg', 32, 32, 16, 16, false, false, 'Carte chiffrée : il faut des géomaticiens pour la lire. Si seulement on connaissait un endroit où il y en a plein…');
INSERT INTO public.objet VALUES (10, 'École Géodata Paris', 'bloque_objet', '0101000020E6100000C286A757CAB20440CFF753E3A56B4840', 15, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f393.svg', 32, 32, 16, 16, true, false, 'Carte déchiffrée : une image de marais avec PARIS écrit en gros dessus.');
INSERT INTO public.objet VALUES (11, 'Point dans le Marais', 'code', '0101000020E6100000068195438BEC0240933A014D846D4840', 15, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f4f0.svg', 32, 32, 16, 16, false, false, 'Journal d''époque sur la loi de pureté de la bière : datant de 1516. « Pour fêter la trouvaille de ce code, comme papi vous l''avez demandé allez prendre une photo sur la tour Eiffel. »');
INSERT INTO public.objet VALUES (12, 'Tour Eiffel', 'bloque_objet', '0101000020E61000004260E5D0225B024076711B0DE06D4840', 15, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f4f7.svg', 32, 32, 16, 16, true, false, 'Photo prise pour papi ! Direction le pub.');
INSERT INTO public.objet VALUES (13, 'Coffre de papi (pub à Dublin)', 'bloque_code', '0101000020E6100000AD69DE718A0E19C0B1BFEC9E3CAC4A40', 8, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f512.svg', 32, 32, 16, 16, false, false, 'La recette est détenue depuis toutes ces années par les maîtres brasseurs du Viaduc Café. Direction le 12e arrondissement !');
INSERT INTO public.objet VALUES (14, 'Viaduc Café (av. Daumesnil, Paris 12e)', 'recuperable', '0101000020E610000096438B6CE7FB024023DBF97E6A6C4840', 14, 'https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/svg/1f37a.svg', 32, 32, 16, 16, false, true, 'Un dernier verre chez le vieil ami de papi : on siffle le tonneau !');


--
-- Data for Name: objet_bloque; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.objet_bloque VALUES (3, 'Je ne reçois que sur recommandation.', 4, 2, NULL);
INSERT INTO public.objet_bloque VALUES (4, '« Big Brother is watching you. » De quelle œuvre vient cette phrase ?', 5, NULL, '1984');
INSERT INTO public.objet_bloque VALUES (6, 'Entrée sur invitation.', 7, 5, NULL);
INSERT INTO public.objet_bloque VALUES (8, 'Lequel est le voleur ? Il faudrait une preuve de son trajet.', 9, 7, NULL);
INSERT INTO public.objet_bloque VALUES (10, 'Apportez-nous la carte à déchiffrer.', 11, 9, NULL);
INSERT INTO public.objet_bloque VALUES (12, 'Papi voulait une photo…', 13, 1, NULL);
INSERT INTO public.objet_bloque VALUES (13, 'Il vous faut le code confié au contact.', 14, NULL, '1516');


--
-- Data for Name: objet_code; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.objet_code VALUES (11, '1516');


--
-- Data for Name: score; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.score VALUES (3, 'Mel', 9909, '2026-11-26 09:19:13.65816+00');
INSERT INTO public.score VALUES (5, 'zizou', 8546, '2026-11-26 09:54:17.542064+00');


--
-- Data for Name: spatial_ref_sys; Type: TABLE DATA; Schema: public; Owner: postgres
--



--
-- Data for Name: geocode_settings; Type: TABLE DATA; Schema: tiger; Owner: postgres
--



--
-- Data for Name: pagc_gaz; Type: TABLE DATA; Schema: tiger; Owner: postgres
--



--
-- Data for Name: pagc_lex; Type: TABLE DATA; Schema: tiger; Owner: postgres
--



--
-- Data for Name: pagc_rules; Type: TABLE DATA; Schema: tiger; Owner: postgres
--



--
-- Data for Name: topology; Type: TABLE DATA; Schema: topology; Owner: postgres
--



--
-- Data for Name: layer; Type: TABLE DATA; Schema: topology; Owner: postgres
--



--
-- Name: objet_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.objet_id_seq', 14, true);


--
-- Name: score_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.score_id_seq', 5, true);


--
-- Name: topology_id_seq; Type: SEQUENCE SET; Schema: topology; Owner: postgres
--

SELECT pg_catalog.setval('topology.topology_id_seq', 1, false);


--
-- Name: objet_bloque objet_bloque_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.objet_bloque
    ADD CONSTRAINT objet_bloque_pkey PRIMARY KEY (id_objet);


--
-- Name: objet_code objet_code_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.objet_code
    ADD CONSTRAINT objet_code_pkey PRIMARY KEY (id_objet);


--
-- Name: objet objet_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.objet
    ADD CONSTRAINT objet_pkey PRIMARY KEY (id);


--
-- Name: score score_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.score
    ADD CONSTRAINT score_pkey PRIMARY KEY (id);


--
-- Name: objet_bloque objet_bloque_id_debloquant_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.objet_bloque
    ADD CONSTRAINT objet_bloque_id_debloquant_fkey FOREIGN KEY (id_debloquant) REFERENCES public.objet(id);


--
-- Name: objet_bloque objet_bloque_id_libere_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.objet_bloque
    ADD CONSTRAINT objet_bloque_id_libere_fkey FOREIGN KEY (id_libere) REFERENCES public.objet(id);


--
-- Name: objet_bloque objet_bloque_id_objet_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.objet_bloque
    ADD CONSTRAINT objet_bloque_id_objet_fkey FOREIGN KEY (id_objet) REFERENCES public.objet(id) ON DELETE CASCADE;


--
-- Name: objet_code objet_code_id_objet_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.objet_code
    ADD CONSTRAINT objet_code_id_objet_fkey FOREIGN KEY (id_objet) REFERENCES public.objet(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

