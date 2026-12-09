"""Postgres -> Kafka.
  python producer.py --snapshot   one-time: send every existing row
  python producer.py              live: forward new changes from cdc_outbox
"""
import argparse
import json
import logging
import time
import psycopg2
from kafka import KafkaProducer
from config import PG, KAFKA, TOPIC, TABLES

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")


def make_producer():
    return KafkaProducer(
        bootstrap_servers=KAFKA,
        acks="all",
        value_serializer=lambda v: json.dumps(v, default=str).encode("utf-8"),
        key_serializer=lambda k: k.encode("utf-8"),
    )


def snapshot(conn, producer):
    with conn.cursor() as cur:
        for t in TABLES:
            if t == "vehicule_transport":
                cur.execute("""
                    SELECT to_jsonb(x) || jsonb_build_object(
                        'type_navire', x.tableoid::regclass::text,
                        '_table', x.tableoid::regclass::text
                    )
                    FROM vehicule_transport x
                """)
            else:
                cur.execute(f"SELECT to_jsonb(x) FROM {t} x")

            n = 0
            for (row,) in cur.fetchall():
                producer.send(TOPIC, key=t, value={
                              "table": t, "op": "r", "data": row})
                n += 1
            logging.info("snapshot %-20s %d rows", t, n)
    producer.flush()


def drain(conn, producer, batch=500):
    """Send pending outbox rows in order, then mark them sent (at-least-once)."""
    with conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                SELECT id, table_name, op, payload
                FROM cdc_outbox
                WHERE sent_at IS NULL
                ORDER BY id
                LIMIT %s
                FOR UPDATE SKIP LOCKED
                """,
                (batch,),
            )
            rows = cur.fetchall()
            for id_, t, op, payload in rows:
                producer.send(TOPIC, key=t, value={
                              "table": t, "op": op, "data": payload})
            producer.flush()
            if rows:
                cur.execute(
                    "UPDATE cdc_outbox SET sent_at = now() WHERE id = ANY(%s)",
                    ([r[0] for r in rows],),
                )
    return len(rows)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--snapshot", action="store_true")
    args = ap.parse_args()

    conn = psycopg2.connect(**PG)
    producer = make_producer()
    try:
        if args.snapshot:
            snapshot(conn, producer)
        else:
            logging.info("watching cdc_outbox ... Ctrl+C to stop")
            while True:
                sent = drain(conn, producer)
                if sent:
                    logging.info("sent %d events", sent)
                else:
                    time.sleep(0.5)
    finally:
        producer.close()
        conn.close()
