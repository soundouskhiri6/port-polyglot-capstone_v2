"""Kafka -> Neo4j idempotent event applier for port-polyglot-capstone."""
import json
import logging
from kafka import KafkaConsumer
from neo4j import GraphDatabase
from config import KAFKA, TOPIC, NEO4J_URI, NEO4J_AUTH

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")

VEHICLE_CHILD_TABLES = {
    "porte_conteneurs",
    "petrolier",
    "cargo_classique",
}
VEHICLE_TABLES = {"vehicule_transport"} | VEHICLE_CHILD_TABLES


def non_null_props(d, keys):
    return {k: d.get(k) for k in keys if d.get(k) is not None}


def navire_props(d):
    props = non_null_props(
        d,
        [
            "nom",
            "immatriculation",
            "capacite_transport_kg",
            "capacite_tonnes",
            "annee_construction",
            "pavillon",
            "id_capitaine",
            "nombre_slots_teu",
            "double_coque",
            "nombre_cales",
        ],
    )
    child_type = d.get("type_navire") or (
        d.get("_table") if d.get("_table") in VEHICLE_CHILD_TABLES else None
    )
    if child_type:
        props["type_navire"] = child_type
    return props


def simple_node(tx, label, key, props_fn, op, d):
    key_val = d.get(key)
    if key_val is None:
        return
    if op == "d":
        tx.run(f"MATCH (n:{label} {{{key}: $k}}) DETACH DELETE n", k=key_val)
    else:
        tx.run(
            f"MERGE (n:{label} {{{key}: $k}}) SET n += $p",
            k=key_val,
            p=props_fn(d),
        )


def conteneur(tx, op, d):
    k = d.get("id_conteneur")
    if k is None:
        return
    if op == "d":
        tx.run("MATCH (c:Conteneur {id_conteneur: $k}) DETACH DELETE c", k=k)
        return

    tx.run(
        """
        MERGE (c:Conteneur {id_conteneur: $k})
        SET c.code_iso = $code_iso,
            c.is_reefer = $is_reefer,
            c.capacite_kg = $capacite_kg,
            c.poids_actuel_kg = $poids_actuel_kg,
            c.temperature_cible_c = $temp_cible
        """,
        k=k,
        code_iso=d.get("code_iso"),
        is_reefer=d.get("is_reefer"),
        capacite_kg=d.get("capacite_kg"),
        poids_actuel_kg=d.get("poids_actuel_kg"),
        temp_cible=d.get("temperature_cible_c"),
    )

    tx.run(
        "MATCH (c:Conteneur {id_conteneur: $k})-[r:APPARTIENT_A]->() DELETE r", k=k)
    owner_id = d.get("id_proprietaire")
    if owner_id is not None:
        tx.run(
            """
            MATCH (c:Conteneur {id_conteneur: $k})
            MERGE (o:Proprietaire {id_proprietaire: $o})
            MERGE (c)-[:APPARTIENT_A]->(o)
            """,
            k=k,
            o=owner_id,
        )


def mission(tx, op, d):
    k = d.get("id_mission")
    if k is None:
        return
    if op == "d":
        tx.run("MATCH (m:Mission {id_mission: $k}) DETACH DELETE m", k=k)
        return

    dd = d.get("date_depart")
    da = d.get("date_arrivee")

    tx.run(
        """
        MERGE (m:Mission {id_mission: $k})
        SET m.code_mission = $code_mission,
            m.statut = $statut,
            m.date_depart = CASE WHEN $dd IS NULL THEN NULL ELSE datetime($dd) END,
            m.date_arrivee = CASE WHEN $da IS NULL THEN NULL ELSE datetime($da) END
        """,
        k=k,
        code_mission=d.get("code_mission"),
        statut=d.get("statut"),
        dd=dd,
        da=da,
    )

    tx.run(
        "MATCH (m:Mission {id_mission: $k})-[r:A_UTILISE|A_PARTI_DE|A_ARRIVE_A]->() DELETE r",
        k=k,
    )
    tx.run(
        """
        MATCH (m:Mission {id_mission: $k})
        FOREACH (_ IN CASE WHEN $nav IS NULL THEN [] ELSE [1] END |
            MERGE (n:Navire {id_vehicule: $nav})
            MERGE (m)-[:A_UTILISE]->(n)
        )
        FOREACH (_ IN CASE WHEN $dep IS NULL THEN [] ELSE [1] END |
            MERGE (p1:Port {id_port: $dep})
            MERGE (m)-[:A_PARTI_DE]->(p1)
        )
        FOREACH (_ IN CASE WHEN $arr IS NULL THEN [] ELSE [1] END |
            MERGE (p2:Port {id_port: $arr})
            MERGE (m)-[:A_ARRIVE_A]->(p2)
        )
        """,
        k=k,
        nav=d.get("id_vehicule"),
        dep=d.get("id_port_depart"),
        arr=d.get("id_port_arrivee"),
    )


def transport(tx, op, d):
    m = d.get("id_mission")
    c = d.get("id_conteneur")
    if m is None or c is None:
        return
    if op == "d":
        tx.run(
            """
            MATCH (:Mission {id_mission: $m})-[r:A_TRANSPORTE]->(:Conteneur {id_conteneur: $c})
            DELETE r
            """,
            m=m,
            c=c,
        )
    else:
        tx.run(
            """
            MERGE (mi:Mission {id_mission: $m})
            MERGE (co:Conteneur {id_conteneur: $c})
            MERGE (mi)-[:A_TRANSPORTE]->(co)
            """,
            m=m,
            c=c,
        )


def apply(tx, ev):
    t = ev.get("table")
    op = ev.get("op")
    d = ev.get("data") or {}

    if t in VEHICLE_TABLES:
        simple_node(tx, "Navire", "id_vehicule", navire_props, op, d)
    elif t == "port":
        simple_node(
            tx,
            "Port",
            "id_port",
            lambda row: non_null_props(
                row, ["nom", "ville", "pays", "capacite_max", "latitude", "longitude"]),
            op,
            d,
        )
    elif t == "proprietaire":
        simple_node(
            tx,
            "Proprietaire",
            "id_proprietaire",
            lambda row: non_null_props(
                row, ["nom_compagnie", "pays", "code_compagnie"]),
            op,
            d,
        )
    elif t == "capitaine":
        simple_node(
            tx,
            "Capitaine",
            "id_capitaine",
            lambda row: non_null_props(
                row, ["nom", "prenom", "numero_licence", "annees_experience"]),
            op,
            d,
        )
    elif t == "conteneur":
        conteneur(tx, op, d)
    elif t == "mission":
        mission(tx, op, d)
    elif t == "mission_conteneur":
        transport(tx, op, d)
    else:
        logging.warning("unknown table %s", t)


def apply_batch(tx, events):
    for ev in events:
        apply(tx, ev)


if __name__ == "__main__":
    consumer = KafkaConsumer(
        TOPIC,
        bootstrap_servers=KAFKA,
        group_id="neo4j-sync",
        auto_offset_reset="earliest",
        enable_auto_commit=False,
        value_deserializer=lambda v: json.loads(v.decode("utf-8")),
    )
    driver = GraphDatabase.driver(NEO4J_URI, auth=NEO4J_AUTH)
    logging.info("consumer ready, waiting for events ...")
    try:
        with driver.session() as session:
            while True:
                polled = consumer.poll(timeout_ms=1000, max_records=200)
                events = [m.value for msgs in polled.values() for m in msgs]
                if not events:
                    continue
                session.execute_write(apply_batch, events)
                consumer.commit()
                logging.info("applied %d events", len(events))
    finally:
        consumer.close()
        driver.close()
