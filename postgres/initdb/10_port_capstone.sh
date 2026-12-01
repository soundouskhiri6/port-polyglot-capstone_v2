#!/bin/sh
set -e
PSQL="psql -q -v ON_ERROR_STOP=1 -U $POSTGRES_USER"
$PSQL -d postgres -f /postgres_neo4j/partA/00_database.sql
for f in 01_schema 02_logic 03_views 04_security 05_seed 06_tests; do
  echo "port_capstone: $f"
  $PSQL -d port_capstone -f /postgres_neo4j/partA/$f.sql
done