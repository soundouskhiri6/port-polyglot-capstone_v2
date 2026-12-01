CREATE CONSTRAINT conteneur_code IF NOT EXISTS
FOR (c:Conteneur) REQUIRE c.code_iso IS UNIQUE;

CREATE CONSTRAINT port_id IF NOT EXISTS
FOR (p:Port) REQUIRE p.id_port IS UNIQUE;

CREATE CONSTRAINT navire_id IF NOT EXISTS
FOR (n:Navire) REQUIRE n.id_vehicule IS UNIQUE;

CREATE CONSTRAINT mission_id IF NOT EXISTS
FOR (m:Mission) REQUIRE m.id_mission IS UNIQUE;

CREATE CONSTRAINT proprietaire_id IF NOT EXISTS
FOR (o:Proprietaire) REQUIRE o.id_proprietaire IS UNIQUE;
