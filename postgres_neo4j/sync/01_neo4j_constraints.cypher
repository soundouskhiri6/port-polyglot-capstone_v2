CREATE CONSTRAINT port_id IF NOT EXISTS FOR (n:Port) REQUIRE n.id_port IS UNIQUE;
CREATE CONSTRAINT proprietaire_id IF NOT EXISTS FOR (n:Proprietaire) REQUIRE n.id_proprietaire IS UNIQUE;
CREATE CONSTRAINT navire_id IF NOT EXISTS FOR (n:Navire) REQUIRE n.id_vehicule IS UNIQUE;
CREATE CONSTRAINT conteneur_id IF NOT EXISTS FOR (n:Conteneur) REQUIRE n.id_conteneur IS UNIQUE;
CREATE CONSTRAINT mission_id IF NOT EXISTS FOR (n:Mission) REQUIRE n.id_mission IS UNIQUE;