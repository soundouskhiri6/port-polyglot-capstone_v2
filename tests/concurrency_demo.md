# Demonstration de concurrence : reservation de quai

Executez les deux blocs dans deux terminaux psql connectes a `port_capstone`.

## Preparation

```sql
DELETE FROM reservation_quai
WHERE date_debut >= '2031-07-01';
```

## Terminal 1

```sql
BEGIN;
CALL reserver_quai(5, 1, '2031-07-01 08:00+01', '2031-07-02 08:00+01');
-- Laisser la transaction ouverte.
```

## Terminal 2

```sql
BEGIN;
CALL reserver_quai(5, 1, '2031-07-01 08:00+01', '2031-07-02 08:00+01');
```

Le terminal 2 reste bloque par le verrou transactionnel tant que le terminal 1 n'a pas valide ou annule sa transaction.

## Terminal 1

```sql
COMMIT;
```

Le terminal 2 reprend ensuite son appel et affiche :

```text
ERROR: Quai 5 deja reserve sur ce creneau
```

Le deuxieme terminal doit alors executer `ROLLBACK;`.

## Nettoyage

```sql
DELETE FROM reservation_quai
WHERE date_debut >= '2031-07-01';
```
