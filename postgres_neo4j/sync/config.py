import os
from dotenv import load_dotenv

load_dotenv()

PG = dict(
    host=os.getenv("PGHOST", "localhost"),
    port=int(os.getenv("PGPORT", "5432")),
    dbname=os.getenv("POSTGRES_DB", "port_capstone"),
    user=os.getenv("POSTGRES_USER", "student"),
    password=os.getenv("POSTGRES_PASSWORD", "student"),
)

KAFKA = os.getenv("KAFKA_BOOTSTRAP", "127.0.0.1:9092")
TOPIC = os.getenv("KAFKA_TOPIC", "port.events")

NEO4J_URI = os.getenv("NEO4J_URI", "bolt://localhost:7687")
NEO4J_AUTH = (
    os.getenv("NEO4J_USER", "neo4j"),
    os.getenv("NEO4J_PASSWORD", "studentpw"),
)

# Snapshot order: reference/parent entities first, link table last
TABLES = [
    "port",
    "proprietaire",
    "capitaine",
    "vehicule_transport",
    "conteneur",
    "mission",
    "conteneur_mission",
]
