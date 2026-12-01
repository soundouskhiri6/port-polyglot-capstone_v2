CREATE TABLE port (
    id_port BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nom VARCHAR(120) NOT NULL,
    ville VARCHAR(100) NOT NULL,
    pays VARCHAR(100) NOT NULL,
    capacite_max INTEGER NOT NULL,
    latitude NUMERIC(9, 6),
    longitude NUMERIC(9, 6),
    CONSTRAINT port_capacite_positive CHECK (capacite_max > 0),
    CONSTRAINT port_latitude_range CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
    CONSTRAINT port_longitude_range CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
    CONSTRAINT port_coordinates_together CHECK ((latitude IS NULL) = (longitude IS NULL))
);

CREATE TABLE capitaine (
    id_capitaine BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    prenom VARCHAR(100) NOT NULL,
    numero_licence VARCHAR(50) NOT NULL UNIQUE,
    annees_experience INTEGER NOT NULL,
    CONSTRAINT capitaine_experience_non_negative CHECK (annees_experience >= 0)
);

CREATE TABLE proprietaire (
    id_proprietaire BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nom_compagnie VARCHAR(150) NOT NULL,
    pays VARCHAR(100) NOT NULL,
    code_compagnie VARCHAR(20) NOT NULL UNIQUE
);

CREATE TABLE vehicule_transport (
    id_vehicule BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nom VARCHAR(120) NOT NULL,
    immatriculation VARCHAR(30) NOT NULL UNIQUE,
    capacite_transport_kg NUMERIC(12, 2) NOT NULL,
    id_capitaine BIGINT NOT NULL,
    CONSTRAINT vehicule_capacite_positive CHECK (capacite_transport_kg > 0),
    CONSTRAINT vehicule_capitaine_fk
        FOREIGN KEY (id_capitaine) REFERENCES capitaine (id_capitaine)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE conteneur (
    id_conteneur BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code_iso VARCHAR(11) NOT NULL UNIQUE,
    id_proprietaire BIGINT NOT NULL,
    is_reefer BOOLEAN NOT NULL DEFAULT FALSE,
    capacite_kg NUMERIC(12, 2) NOT NULL,
    poids_actuel_kg NUMERIC(12, 2) NOT NULL DEFAULT 0,
    temperature_cible_c NUMERIC(5, 2),
    CONSTRAINT conteneur_code_iso_format CHECK (code_iso ~ '^[A-Z]{4}[0-9]{7}$'),
    CONSTRAINT conteneur_capacite_positive CHECK (capacite_kg > 0),
    CONSTRAINT conteneur_poids_valide
        CHECK (poids_actuel_kg >= 0 AND poids_actuel_kg <= capacite_kg),
    CONSTRAINT conteneur_temperature_reefer
        CHECK (
            (is_reefer AND temperature_cible_c BETWEEN -40 AND 30)
            OR (NOT is_reefer AND temperature_cible_c IS NULL)
        ),
    CONSTRAINT conteneur_proprietaire_fk
        FOREIGN KEY (id_proprietaire) REFERENCES proprietaire (id_proprietaire)
        ON UPDATE CASCADE ON DELETE RESTRICT
);
