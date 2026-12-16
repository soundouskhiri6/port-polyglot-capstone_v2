# Replaces the CSV export/import step of run_a_b.ps1
$ErrorActionPreference = "Stop"

# load .env into this PowerShell session
Get-Content .env | ForEach-Object {
    if ($_ -match '^\s*([^#=\s]+)\s*=\s*(.*)$') { Set-Item "env:$($matches[1])" $matches[2].Trim() }
}

docker compose -f docker-compose.yml -f docker-compose.kafka.yml --profile sql --profile graph up -d
if ($LASTEXITCODE -ne 0) { throw "Failed to start PostgreSQL, Neo4j, and Kafka." }
Start-Sleep -Seconds 20

# 1) Postgres: outbox + triggers      2) Neo4j: constraints
Get-Content postgres_neo4j/sync/00_cdc.sql -Raw | docker compose -f docker-compose.yml -f docker-compose.kafka.yml --profile sql --profile graph exec -T postgres psql -U $env:POSTGRES_USER -d $env:POSTGRES_DB
if ($LASTEXITCODE -ne 0) { throw "Failed to install PostgreSQL CDC triggers." }
Get-Content postgres_neo4j/sync/01_neo4j_constraints.cypher -Raw | docker compose -f docker-compose.yml -f docker-compose.kafka.yml --profile sql --profile graph exec -T neo4j cypher-shell -u neo4j -p $env:NEO4J_PASSWORD
if ($LASTEXITCODE -ne 0) { throw "Failed to install Neo4j constraints." }

$python = Get-Command py -ErrorAction SilentlyContinue
if (-not $python) { throw "Python Launcher 'py' was not found." }
& $python.Source -m pip install -r postgres_neo4j/sync/requirements.txt
if ($LASTEXITCODE -ne 0) { throw "Failed to install sync requirements." }
$dir = Join-Path (Get-Location) "postgres_neo4j/sync"

# 3) consumer in its own window, then initial snapshot, then live producer in its own window
Start-Process powershell -WorkingDirectory $dir -ArgumentList "-NoExit","-Command","py consumer.py"
& $python.Source "$dir/producer.py" --snapshot
if ($LASTEXITCODE -ne 0) { throw "The initial PostgreSQL snapshot failed." }
Start-Process powershell -WorkingDirectory $dir -ArgumentList "-NoExit","-Command","py producer.py"
Write-Host "Pipeline running. Kafka UI: http://localhost:8080  Neo4j: http://localhost:7474"