# Etude de performance PostgreSQL

Les trois requetes avant/apres gardent le meme filtre et les memes colonnes. Le jeu de mesure ajoute au minimum 200 000 lignes a la base de la partie A : 80 000 conteneurs, 40 000 missions et 80 000 associations.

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
| Q4 | Conteneurs dont le tableau `matieres_dangereuses` contient `toxique` | Index GIN sur le tableau `matieres_dangereuses` |
| Q5 | Prochaine mission au depart d'un port, apres une date donnee | Index B-tree sur `(id_port_depart, date_depart, id_mission)`, correspondant au filtre et a l'ordre |

L'index BRIN sur `mission(date_depart)` est destine aux scans de plages temporelles larges lorsque les lignes restent physiquement proches de l'ordre des dates. Le B-tree de Q5 convient mieux a une recherche selective par port qui doit retourner la premiere mission. Les tableaux de services des ports ne recoivent pas d'index GIN ici : la table `port` est petite, et aucun benchmark de recherche sur ces services n'est defini.

## Releves

Mesures locales capturees le 2026-12-15 avec PostgreSQL 18, sur 82 000 conteneurs, 41 005 missions et 87 998 associations. Chaque valeur est la mediane de cinq executions apres une execution de chauffe ; les buffers indiquent le total `shared hit + read` du plan racine. Q4 retourne 245 lignes.

Q5 a ete mesuree dans une table temporaire de 41 005 missions (1 005 missions de reference et 40 000 generees selon le meme schema temporel que le jeu de mesure) afin de ne pas modifier la base persistante. L'index a ete cree dans la meme transaction puis annulee. Pour Q5, les buffers sont `local hit + read`, car la table temporaire utilise les buffers locaux PostgreSQL ; ils ne sont donc pas directement comparables aux buffers partages de Q1-Q4. Les valeurs sont des medianes apres une chauffe et cinq executions mesurees. Les temps dependent du materiel, de la charge et du cache ; refaire les mesures dans son propre environnement.

| Requete | Temps avant (ms) | Temps apres (ms) | Buffers avant | Buffers apres | Plan avant -> apres |
|---|---:|---:|---:|---:|---|
| Q1 | 30.238 | 0.366 | 1393 | 28 | Seq Scan + Sort -> Index Only Scan |
| Q2 | 8.626 | 0.082 | 469 | 4 | Seq Scan + Sort -> Index Only Scan |
| Q3 | 12.104 | 0.361 | 751 | 12 | Seq Scan + Sort -> Index Scan |
| Q4 | 33.955 | 2.531 | 1387 | 235 | Seq Scan -> Bitmap Heap Scan + GIN Bitmap Index Scan |
| Q5 | 6.661 | 0.059 | 470 | 3 | Seq Scan + Sort -> Index Scan |

Les index accelerent les lectures ciblees, mais consomment de l'espace et ajoutent du travail aux insertions et mises a jour. Conserver un index uniquement si les mesures et la charge attendue le justifient.

## Bonus Citus : comparaison mono-noeud / distribuee

Le profil `citus` ajoute un coordinateur Citus et deux workers sans remplacer PostgreSQL. Il demarre aussi le service PostgreSQL existant, utilise comme source des donnees. Termine d'abord les etapes 1 et 2 ci-dessus pour que `port_capstone` contienne le jeu de mesure.

Depuis la racine du projet :

1. Demarrer PostgreSQL et le cluster Citus :

   ```powershell
   docker compose --profile citus up -d
   ```

2. Verifier que les deux workers sont enregistres :

   ```powershell
   docker compose --profile citus exec -T citus-coordinator psql -U student -d port_capstone -c "SELECT * FROM citus_get_active_worker_nodes();"
   ```

3. Creer une copie mono-noeud sans index additionnels. Le script exige au moins 80 000 lignes dans le manifeste :

   ```powershell
   docker compose --profile citus exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /workspace/citus/02_prepare_single_node.sql
   ```

4. Copier cette meme table au coordinateur, puis la distribuer par `id_mission` avec `create_distributed_table` :

   ```powershell
   docker compose --profile citus exec -T citus-coordinator psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /workspace/citus/03_prepare_distributed.sql
   ```

5. Executer la meme requete mesuree sur chaque copie :

   ```powershell
   docker compose --profile citus exec -T postgres psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /workspace/citus/04_query_single_node.sql
   docker compose --profile citus exec -T citus-coordinator psql -v ON_ERROR_STOP=1 -U student -d port_capstone -f /workspace/citus/05_query_distributed.sql
   ```

Les scripts retournent `EXPLAIN (ANALYZE, BUFFERS)` et le temps d'execution. Repete chaque requete cinq fois apres une execution de chauffe, puis compare la mediane du temps d'execution et les buffers lus. Les deux copies ont les memes donnees et aucun index additionnel. Le plan Citus doit montrer la repartition des taches entre shards/workers. Avec 80 000 associations et deux workers sur un seul ordinateur, Citus peut etre plus lent a cause du cout de coordination ; rapporte les mesures observees plutot que de supposer un gain.

Pour refaire la comparaison, relance les scripts `02_prepare_single_node.sql` et `03_prepare_distributed.sql`, puis les deux requetes. Ils recreent uniquement le schema de benchmark `citus_benchmark`.

Exemple de mesure locale (87 998 lignes, trois executions de chauffe, puis mediane de cinq mesures) :

| Mode | Temps median (ms) | Plan observe |
|---|---:|---|
| PostgreSQL mono-noeud | 81.514 | Seq Scan + HashAggregate |
| Citus, deux workers | 101.443 | Citus Adaptive, 32 taches distribuees |

Ce resultat montre un surcout d'environ 24 % pour Citus sur cette petite charge et cette machine. Releve tes propres mesures : les temps absolus dependent du materiel, de la charge et du cache.
