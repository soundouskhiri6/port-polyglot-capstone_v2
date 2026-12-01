# Justification du choix de Neo4j

## Motif d'accès

La partie graphe est adaptée aux questions qui partent d'un conteneur et suivent ses
missions, ses ports, ses navires et les autres conteneurs associés. Ces parcours peuvent
changer de profondeur et ne peuvent pas toujours être exprimés simplement avec une liste
fixe de jointures.

## Pourquoi Neo4j

Neo4j conserve explicitement les nœuds et les relations. Cypher permet d'écrire
directement les parcours, les voisins et les plus courts chemins. Cela rend les requêtes
d'investigation et de traçabilité plus lisibles.

## Ce que PostgreSQL seul demanderait

Avec PostgreSQL seul, ces questions nécessiteraient plusieurs jointures sur les tables
de relation, ou des requêtes récursives avec gestion explicite des cycles. L'écriture
reste possible, mais devient plus complexe lorsque la profondeur varie.

## Limite

Neo4j est alimenté par export CSV depuis PostgreSQL. Le graphe peut donc être légèrement
en retard après une modification. PostgreSQL reste la source de vérité du système.
