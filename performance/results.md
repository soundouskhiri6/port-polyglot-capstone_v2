# Etude de performance PostgreSQL

Les trois requetes avant/apres gardent le meme filtre et les memes colonnes. Le jeu de mesure ajoute 50 000 conteneurs, 25 000 missions et 50 000 associations a la base de la partie A.

## Protocole

Depuis la racine du projet, avec Docker Desktop demarre :

1. Construire la base de la partie A si elle n'existe pas :

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\postgres_neo4j\run_a_b.ps1
   ```

2. Generer le volume de mesure (une seule fois par base) :

   ```powershell
   docker compose --profile sql exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /workspace/scripts/generate_data.sql
   ```

3. Copier les scripts de performance dans le conteneur :

   ```powershell
   docker compose --profile sql cp .\performance postgres:/tmp/performance
   ```

4. Mesurer sans les index :

   ```powershell
   docker compose --profile sql exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /tmp/performance/01_queries_before.sql
   ```

5. Creer les index puis mesurer les memes requetes :

   ```powershell
   docker compose --profile sql exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /tmp/performance/02_indexes.sql
   docker compose --profile sql exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /tmp/performance/03_queries_after.sql
   ```

Pour refaire une mesure propre, recreer la base avec `run_a_b.ps1`, puis reprendre a l'etape 2. Le script de generation refuse une seconde execution afin d'eviter les doublons.

## Requetes et index

| Requete | Parcours mesure | Index ajoute |
|---|---|---|
| Q1 | Conteneurs frigorifiques au port, temperature cible entre -20 et -15 °C | Index partiel sur la temperature, incluant les colonnes affichees |
| Q2 | Missions terminees arrivees au port 3 pendant une semaine | Index composite sur le port d'arrivee et la date prevue |
| Q3 | Conteneurs associes a une mission | Index sur `conteneur_mission(id_mission, id_conteneur)` |

## Releves

Inscrire les valeurs fournies par `EXPLAIN (ANALYZE, BUFFERS)` apres execution. Ne pas comparer des executions si la taille des donnees, la version de PostgreSQL ou les parametres du conteneur ont change.

| Requete | Temps avant (ms) | Temps apres (ms) | Buffers avant | Buffers apres | Plan observe |
|---|---:|---:|---:|---:|---|
| Q1 | A mesurer | A mesurer | A mesurer | A mesurer | A completer |
| Q2 | A mesurer | A mesurer | A mesurer | A mesurer | A completer |
| Q3 | A mesurer | A mesurer | A mesurer | A mesurer | A completer |

Les index accelerent les lectures ciblees, mais consomment de l'espace et ajoutent du travail aux insertions et mises a jour. Conserver un index uniquement si les mesures et la charge attendue le justifient.
