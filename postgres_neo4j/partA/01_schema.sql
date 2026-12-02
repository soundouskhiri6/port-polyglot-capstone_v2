-- Composant A : schema (11 tables + 3 tables filles)
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- Type composite : les trois dimensions sont toujours utilisees ensemble
CREATE TYPE dimensions_t AS (
  longueur_m numeric(4,2),
  largeur_m  numeric(4,2),
  hauteur_m  numeric(4,2)
);

CREATE TABLE port (
  id_port int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nom text NOT NULL UNIQUE,
  ville text NOT NULL,
  capacite_max_navires int NOT NULL CHECK (capacite_max_navires > 0),
  latitude  numeric(9,6) NOT NULL CHECK (latitude  BETWEEN -90 AND 90),
  longitude numeric(9,6) NOT NULL CHECK (longitude BETWEEN -180 AND 180),
  services_disponibles text[] NOT NULL DEFAULT '{}'
);

CREATE TABLE quai (
  id_quai int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_port int NOT NULL REFERENCES port,
  numero int NOT NULL CHECK (numero > 0),
  UNIQUE (id_port, numero)
);

CREATE TABLE capitaine (
  id_capitaine int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nom text NOT NULL,
  prenom text NOT NULL,
  numero_licence text NOT NULL UNIQUE,
  annees_experience int NOT NULL CHECK (annees_experience >= 0)
);

CREATE TABLE proprietaire (
  id_proprietaire int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nom_compagnie text NOT NULL,
  pays text NOT NULL,
  code_compagnie text NOT NULL UNIQUE,
  role_bd name UNIQUE          -- relie un compte armateur a sa compagnie (RLS)
);

-- Heritage : une sequence commune pour des identifiants uniques entre filles
CREATE SEQUENCE vehicule_seq;

CREATE TABLE vehicule_transport (
  id_vehicule int PRIMARY KEY DEFAULT nextval('vehicule_seq'),
  nom text NOT NULL,
  immatriculation text NOT NULL UNIQUE,
  capacite_tonnes numeric(10,2) NOT NULL CHECK (capacite_tonnes > 0),
  annee_construction int NOT NULL CHECK (annee_construction >= 1950),
  pavillon text NOT NULL
);

-- PK et UNIQUE ne sont pas herites : chaque fille les redeclare
CREATE TABLE porte_conteneurs (
  nombre_slots_teu int NOT NULL CHECK (nombre_slots_teu > 0),
  PRIMARY KEY (id_vehicule), UNIQUE (immatriculation)
) INHERITS (vehicule_transport);

CREATE TABLE petrolier (
  double_coque boolean NOT NULL,
  PRIMARY KEY (id_vehicule), UNIQUE (immatriculation)
) INHERITS (vehicule_transport);

CREATE TABLE cargo_classique (
  nombre_cales int NOT NULL CHECK (nombre_cales > 0),
  PRIMARY KEY (id_vehicule), UNIQUE (immatriculation)
) INHERITS (vehicule_transport);

CREATE TABLE conteneur (
  id_conteneur int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code_iso char(11) NOT NULL UNIQUE CHECK (code_iso ~ '^[A-Z]{4}[0-9]{7}$'),
  id_proprietaire int NOT NULL REFERENCES proprietaire,
  is_frigorifique boolean NOT NULL DEFAULT false,
  temp_cible numeric(5,2),
  dimensions dimensions_t NOT NULL,
  matieres_dangereuses text[] NOT NULL DEFAULT '{}',
  poids_max_kg numeric(8,2) NOT NULL CHECK (poids_max_kg > 0),
  poids_actuel_kg numeric(8,2) NOT NULL DEFAULT 0,
  statut text NOT NULL DEFAULT 'au_port'
    CHECK (statut IN ('au_port','en_mer','en_inspection')),
  CHECK (is_frigorifique = (temp_cible IS NOT NULL)),
  CHECK (poids_actuel_kg BETWEEN 0 AND poids_max_kg)
);

CREATE TABLE mission (
  id_mission int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_vehicule int NOT NULL,    -- verifie par trigger (heritage)
  id_capitaine int NOT NULL REFERENCES capitaine,
  id_port_depart  int NOT NULL REFERENCES port,
  id_port_arrivee int NOT NULL REFERENCES port,
  date_depart timestamptz NOT NULL,
  date_arrivee_prevue timestamptz NOT NULL,
  date_arrivee_reelle timestamptz,
  statut text NOT NULL DEFAULT 'planifiee'
    CHECK (statut IN ('planifiee','en_cours','terminee','annulee')),
  CHECK (id_port_depart <> id_port_arrivee),
  CHECK (date_arrivee_prevue > date_depart),
  CHECK (date_arrivee_reelle > date_depart),
  CONSTRAINT pas_de_chevauchement_mission_vehicule
    EXCLUDE USING gist (
      id_vehicule WITH =,
      (tstzrange(
        date_depart,
        COALESCE(date_arrivee_reelle, date_arrivee_prevue),
        '[)'
      )) WITH &&
    )
    WHERE (statut <> 'annulee')
);

CREATE TABLE conteneur_mission (
  id_conteneur int NOT NULL REFERENCES conteneur,
  id_mission int NOT NULL REFERENCES mission,
  position_bord text NOT NULL,
  date_chargement timestamptz NOT NULL,
  date_dechargement timestamptz,
  poids_verifie_kg numeric(8,2) CHECK (poids_verifie_kg > 0),
  PRIMARY KEY (id_conteneur, id_mission),
  CHECK (date_dechargement > date_chargement)
);

CREATE TABLE reservation_quai (
  id_reservation int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_quai int NOT NULL REFERENCES quai,
  id_mission int NOT NULL REFERENCES mission,
  date_debut timestamptz NOT NULL,
  date_fin timestamptz NOT NULL,
  statut text NOT NULL DEFAULT 'confirmee' CHECK (statut IN ('confirmee','annulee')),
  CHECK (date_fin > date_debut),
  CONSTRAINT pas_de_chevauchement
    EXCLUDE USING gist (id_quai WITH =, tstzrange(date_debut, date_fin) WITH &&)
    WHERE (statut = 'confirmee')
);

CREATE TABLE frais_portuaire (
  id_frais int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_reservation int NOT NULL REFERENCES reservation_quai,
  type_frais text NOT NULL,
  montant_dzd numeric(12,2) NOT NULL CHECK (montant_dzd >= 0),
  date_emission date NOT NULL DEFAULT current_date,
  UNIQUE (id_reservation, type_frais)
);

CREATE TABLE inspection_douane (
  id_inspection int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_conteneur int NOT NULL REFERENCES conteneur,
  id_port int NOT NULL REFERENCES port,
  date_inspection timestamptz NOT NULL DEFAULT now(),
  agent name NOT NULL DEFAULT current_user,
  resultat text NOT NULL CHECK (resultat IN ('conforme','non_conforme','saisie')),
  rapport text
);
-- Les index de Q1, Q2, Q3 (composant C) ne sont PAS crees ici : il faut mesurer avant.
