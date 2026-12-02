// 1. Chronological itinerary of a container
WITH 'MARU0000001' AS code
MATCH (c:Conteneur {code_iso: code})-[v:A_VISITE]->(p:Port)
RETURN p.nom, v.date_visite
ORDER BY v.date_visite;

// 2. Containers that visited the same ports
WITH 'MARU0000001' AS code
MATCH (s:Conteneur {code_iso: code})-[:A_VISITE]->(p:Port)
      <-[:A_VISITE]-(c:Conteneur)
WHERE c <> s
RETURN c.code_iso, count(DISTINCT p) AS ports_communs
ORDER BY ports_communs DESC, c.code_iso
LIMIT 20;

// 3. Shortest contact route between two containers
WITH 'MARU0000001' AS code_a, 'DZCU0000039' AS code_b
MATCH (a:Conteneur {code_iso: code_a}), (b:Conteneur {code_iso: code_b})
MATCH chemin = shortestPath((a)-[:A_TRANSPORTE*..8]-(b))
RETURN [n IN nodes(chemin) |
  coalesce(n.code_iso, 'Mission ' + toString(n.id_mission))] AS chaine,
  length(chemin) AS sauts;

// 4. Most frequently visited ports by reefer containers
MATCH (c:Conteneur {is_frigorifique: true})-[:A_VISITE]->(p:Port)
RETURN p.nom,
       count(*) AS visites,
       count(DISTINCT c) AS conteneurs
ORDER BY visites DESC;

// 5. Ship and owner used for a container
WITH 'MARU0000001' AS code
MATCH (c:Conteneur {code_iso: code})<-[:A_TRANSPORTE]-(m:Mission)-[:A_UTILISE]->(n:Navire),
      (c)-[:APPARTIENT_A]->(o:Proprietaire)
RETURN m.id_mission, n.nom, o.nom_compagnie
ORDER BY m.id_mission;

// 6. Containers that visited ports offering customs services
MATCH (c:Conteneur)-[:A_VISITE]->(p:Port {has_customs_service: true})
WITH c, collect(DISTINCT p.nom) AS ports_avec_douane
OPTIONAL MATCH (c)<-[:A_TRANSPORTE]-(:Mission)-[:A_TRANSPORTE]->(autre:Conteneur)
WHERE autre <> c
RETURN c.code_iso,
       ports_avec_douane,
       count(DISTINCT autre) AS contacts_directs
ORDER BY contacts_directs DESC, c.code_iso
LIMIT 20;
