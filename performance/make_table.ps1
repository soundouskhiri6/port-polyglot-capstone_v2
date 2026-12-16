# Runs before -> indexes -> after, and writes the markdown table to performance\table.md
$ErrorActionPreference = "Stop"
$psql = { param($f) docker compose --profile sql exec -T postgres psql -U student -d port_capstone -f "/tmp/performance/$f" 2>&1 | Out-String }

function Parse-Run($text) {
  $res = @{}; $q = $null
  foreach ($line in $text -split "`r?`n") {
    if ($line -match '^(Q\d) -') { $q = $matches[1]; $res[$q] = @{ ms = $null; buf = $null }; continue }
    if ($q -and $null -eq $res[$q].buf -and $line -match 'Buffers: shared ([^,]*)') {
      $b = 0
      foreach ($m in [regex]::Matches($matches[1], '(hit|read)=(\d+)')) { $b += [int]$m.Groups[2].Value }
      $res[$q].buf = $b            # first Buffers line after the label = root node
    }
    if ($q -and $line -match 'Execution Time: ([\d.]+) ms') { $res[$q].ms = [double]$matches[1] }
  }
  $res
}

function Measure-Phase($file, $runs = 5) {
  & $psql $file | Out-Null                       # warm-up run, discarded
  $all = 1..$runs | ForEach-Object { Parse-Run (& $psql $file) }
  $out = @{}
  foreach ($q in $all[0].Keys) {
    $ms = @($all | ForEach-Object { $_[$q].ms }) | Sort-Object
    $out[$q] = @{ ms = $ms[[int]($ms.Count / 2)]; buf = $all[0][$q].buf }   # median
  }
  $out
}docker compose --profile sql cp .\performance postgres:/tmp/performance | Out-Null
$before = Measure-Phase "01_queries_before.sql"
& $psql "02_indexes.sql" | Out-Null
$after  = Measure-Phase "03_queries_after.sql"

$rows = foreach ($q in ($before.Keys | Sort-Object)) {
  $b = $before[$q]; $a = $after[$q]
  "| $q | {0:N3} | {1:N3} | x{2:N0} | {3} | {4} |" -f $b.ms, $a.ms, ($b.ms / $a.ms), $b.buf, $a.buf
}
$table = @("| Requete | Avant (ms) | Apres (ms) | Gain | Buffers avant | Buffers apres |",
           "|---|---:|---:|---:|---:|---:|") + $rows
$table | Set-Content .\performance\table.md -Encoding UTF8
$table