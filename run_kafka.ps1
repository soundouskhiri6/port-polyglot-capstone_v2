# Replaces the CSV export/import step of run_a_b.ps1
$ErrorActionPreference = "Stop"

# load .env into this PowerShell session
Get-Content .env | ForEach-Object {
    if ($_ -match '^\s*([^#=\s]+)\s*=\s*(.*)$') { Set-Item "env:$($matches[1])" $matches[2].Trim() }
}

docker compose -f docker-compose.yml -f docker-compose.kafka.yml up -d
Start-Sleep -Seconds 20

# 1) Postgres: outbox + triggers      2) Neo4j: constraints
Get-Content postgres_neo4j/sync/00_cdc.sql -Raw | docker exec -i postgres psql -U $env:POSTGRES_USER -d $env:POSTGRES_DB
Get-Content postgres_neo4j/sync/01_neo4j_constraints.cypher -Raw | docker exec -i neo4j cypher-shell -u neo4j -p $env:NEO4J_PASSWORD

pip install -r postgres_neo4j/sync/requirements.txt
$dir = Join-Path (Get-Location) "postgres_neo4j/sync"

# 3) consumer in its own window, then initial snapshot, then live producer in its own window
Start-Process powershell -ArgumentList "-NoExit","-Command","cd '$dir'; python consumer.py"
python "$dir/producer.py" --snapshot
Start-Process powershell -ArgumentList "-NoExit","-Command","cd '$dir'; python producer.py"
Write-Host "Pipeline running. Kafka UI: http://localhost:8080  Neo4j: http://localhost:7474"