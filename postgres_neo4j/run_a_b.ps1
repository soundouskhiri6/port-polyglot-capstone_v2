# Builds component A (PostgreSQL) then component B (Neo4j).
# Run from the folder that contains docker-compose.yml:
#   powershell -ExecutionPolicy Bypass -File .\postgres_neo4j\run_a_b.ps1
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

function dc {
    docker compose --profile sql --profile graph @args
    if ($LASTEXITCODE -ne 0) { throw "Failed: docker compose $args" }
}
function Wait-Service($name, $cmd) {
    Write-Host "Waiting for $name..."
    foreach ($i in 1..60) {
        $ErrorActionPreference = 'Continue'
        docker compose --profile sql --profile graph exec -T $name sh -c $cmd *> $null
        $ok = ($LASTEXITCODE -eq 0)
        $ErrorActionPreference = 'Stop'
        if ($ok) { return }
        Start-Sleep -Seconds 3
    }
    throw "$name is not ready. Check: docker compose logs $name"
}

$psql = 'psql -q -v ON_ERROR_STOP=1 -U ${POSTGRES_USER:-postgres}'
$cy   = 'cypher-shell -u neo4j -p ${NEO4J_AUTH#*/} --fail-fast'

dc up -d
Wait-Service 'postgres' 'pg_isready -h localhost'
Wait-Service 'neo4j' "echo 'RETURN 1;' | $cy"

Write-Host '--- A: PostgreSQL'
dc cp postgres_neo4j postgres:/tmp/postgres_neo4j
dc exec -T postgres sh -c "$psql -d postgres -f /tmp/postgres_neo4j/partA/00_database.sql"
foreach ($f in '01_schema','02_logic','03_views','04_security','05_seed','06_tests') {
    Write-Host "    $f"
    dc exec -T postgres sh -c "$psql -d port_capstone -f /tmp/postgres_neo4j/partA/$f.sql"
}

Write-Host '--- B: export CSV'
dc exec -T postgres sh -c "$psql -d port_capstone -f /workspace/scripts/export_neo4j.sql"

Write-Host '--- B: load Neo4j'
dc exec -T neo4j sh -c "$cy -f /workspace/neo4j-scripts/01_constraints.cypher"
dc exec -T neo4j sh -c "$cy -f /workspace/neo4j-scripts/02_load.cypher"

Write-Host '--- B: example queries'
dc exec -T neo4j sh -c "$cy -f /workspace/neo4j-scripts/03_queries.cypher"
Write-Host 'DONE'
