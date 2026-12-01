DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'port_nom_ville_unique'
          AND conrelid = 'port'::regclass
    ) THEN
        ALTER TABLE port
            ADD CONSTRAINT port_nom_ville_unique UNIQUE (nom, ville);
    END IF;
END
$$;

CREATE TABLE IF NOT EXISTS mission (
    id_mission BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code_mission VARCHAR(30) NOT NULL UNIQUE,
    id_vehicule BIGINT NOT NULL,
    id_port_depart BIGINT NOT NULL,
    id_port_arrivee BIGINT NOT NULL,
    date_depart TIMESTAMPTZ NOT NULL,
    date_arrivee TIMESTAMPTZ,
    statut VARCHAR(20) NOT NULL DEFAULT 'planifiee',
    CONSTRAINT mission_ports_differents CHECK (id_port_depart <> id_port_arrivee),
    CONSTRAINT mission_arrivee_apres_depart
        CHECK (date_arrivee IS NULL OR date_arrivee >= date_depart),
    CONSTRAINT mission_statut_valide
        CHECK (statut IN ('planifiee', 'en_cours', 'terminee', 'annulee')),
    CONSTRAINT mission_vehicule_fk
        FOREIGN KEY (id_vehicule) REFERENCES vehicule_transport (id_vehicule)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT mission_port_depart_fk
        FOREIGN KEY (id_port_depart) REFERENCES port (id_port)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT mission_port_arrivee_fk
        FOREIGN KEY (id_port_arrivee) REFERENCES port (id_port)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS mission_conteneur (
    id_mission BIGINT NOT NULL,
    id_conteneur BIGINT NOT NULL,
    PRIMARY KEY (id_mission, id_conteneur),
    CONSTRAINT mission_conteneur_mission_fk
        FOREIGN KEY (id_mission) REFERENCES mission (id_mission)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT mission_conteneur_conteneur_fk
        FOREIGN KEY (id_conteneur) REFERENCES conteneur (id_conteneur)
        ON UPDATE CASCADE ON DELETE RESTRICT
);
