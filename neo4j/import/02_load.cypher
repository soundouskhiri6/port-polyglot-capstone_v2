LOAD CSV WITH HEADERS FROM 'file:///ports.csv' AS row
MERGE (p:Port {id_port: toInteger(row.id_port)})
SET p.nom = row.nom,
    p.ville = row.ville,
    p.has_customs_service = toBoolean(row.has_customs_service);

LOAD CSV WITH HEADERS FROM 'file:///proprietaires.csv' AS row
MERGE (o:Proprietaire {id_proprietaire: toInteger(row.id_proprietaire)})
SET o.nom_compagnie = row.nom_compagnie,
    o.pays = row.pays,
    o.code_compagnie = row.code_compagnie;

LOAD CSV WITH HEADERS FROM 'file:///navires.csv' AS row
MERGE (n:Navire {id_vehicule: toInteger(row.id_vehicule)})
SET n.nom = row.nom,
    n.immatriculation = row.immatriculation,
    n.type_navire = row.type_navire;

LOAD CSV WITH HEADERS FROM 'file:///conteneurs.csv' AS row
MERGE (c:Conteneur {code_iso: row.code_iso})
SET c.is_frigorifique = toBoolean(row.is_frigorifique),
    c.temp_cible = toFloat(row.temp_cible),
    c.statut = row.statut
WITH c, row
MATCH (o:Proprietaire {id_proprietaire: toInteger(row.id_proprietaire)})
MERGE (c)-[:APPARTIENT_A]->(o);

LOAD CSV WITH HEADERS FROM 'file:///missions.csv' AS row
MERGE (m:Mission {id_mission: toInteger(row.id_mission)})
SET m.date_depart = datetime(row.date_depart),
    m.statut = row.statut
WITH m, row
MATCH (n:Navire {id_vehicule: toInteger(row.id_vehicule)})
MATCH (d:Port {id_port: toInteger(row.id_port_depart)})
MATCH (a:Port {id_port: toInteger(row.id_port_arrivee)})
MERGE (m)-[:A_UTILISE]->(n)
MERGE (m)-[:A_PARTI_DE]->(d)
MERGE (m)-[:A_ARRIVE_A]->(a);

LOAD CSV WITH HEADERS FROM 'file:///transports.csv' AS row
MATCH (m:Mission {id_mission: toInteger(row.id_mission)})
MATCH (c:Conteneur {code_iso: row.code_iso})
MERGE (m)-[:A_TRANSPORTE]->(c);

LOAD CSV WITH HEADERS FROM 'file:///visites.csv' AS row
MATCH (c:Conteneur {code_iso: row.code_iso})
MATCH (p:Port {id_port: toInteger(row.id_port)})
MERGE (c)-[:A_VISITE {
  id_mission: toInteger(row.id_mission),
  date_visite: datetime(row.date_visite)
}]->(p);
