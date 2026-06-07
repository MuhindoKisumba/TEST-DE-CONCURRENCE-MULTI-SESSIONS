#  Tests de Concurrence Multi-Sessions PostgreSQL

##  Présentation

Ce projet démontre comment tester la gestion de la concurrence dans PostgreSQL à l'aide des transactions, du verrouillage de lignes (`FOR UPDATE`) et des outils de diagnostic intégrés.

L'objectif est de garantir l'intégrité des données lors d'accès simultanés à un même enregistrement, notamment dans les systèmes de gestion de stock, ERP, facturation, e-commerce ou applications transactionnelles.

---

#  Objectifs

Les tests permettent de vérifier :

- Le fonctionnement du verrouillage pessimiste (`FOR UPDATE`)
- La protection contre les mises à jour concurrentes
- La prévention des incohérences de stock
- La détection des sessions bloquées
- La surveillance des verrous PostgreSQL
- La cohérence des données après plusieurs transactions simultanées

---

#  Architecture du Test

Le scénario repose sur trois sessions distinctes :

| Session | Rôle |
|----------|--------|
| Session 1 | Verrouille et modifie le stock |
| Session 2 | Tente d'accéder à la même ligne |
| Session 3 | Effectue une lecture simple |
| Diagnostic | Analyse les verrous actifs |
| Contrôle | Vérifie la cohérence finale |

---

#  Session 1 : Verrouillage de la Ligne

La première session :

1. Démarre une transaction.
2. Verrouille une ligne avec `FOR UPDATE`.
3. Modifie le stock.
4. Simule un traitement long avec `pg_sleep(30)`.
5. Libère le verrou avec `COMMIT`.

## Exemple

```sql
BEGIN;

SELECT *
FROM article
WHERE id_article = 1
FOR UPDATE;

UPDATE article
SET stock = stock - 5
WHERE id_article = 1;

SELECT pg_sleep(30);

COMMIT;
```

### Résultat attendu

- La ligne est verrouillée.
- Aucun autre utilisateur ne peut la modifier.
- Les autres transactions doivent attendre.

---

#  Session 2 : Attente du Verrou

La deuxième session tente d'accéder à la même ligne.

```sql
BEGIN;

SELECT *
FROM article
WHERE id_article = 1
FOR UPDATE;

UPDATE article
SET stock = stock - 2
WHERE id_article = 1;

COMMIT;
```

### Résultat attendu

- PostgreSQL bloque temporairement la requête.
- L'exécution reprend uniquement après le `COMMIT` de la Session 1.
- Aucune perte de mise à jour.

---

#  Session 3 : Lecture Concurrente

Une lecture simple peut être réalisée pendant les transactions.

```sql
SELECT *
FROM article
WHERE id_article = 1;
```

### Résultat attendu

- Lecture autorisée.
- Aucun verrou exclusif sur la consultation.
- Respect du niveau d'isolation PostgreSQL.

---

#  Test de Timeout

Le test vérifie qu'une transaction ne reste pas bloquée indéfiniment.

```sql
BEGIN;

SET LOCAL lock_timeout = '5s';

SELECT *
FROM article
WHERE id_article = 1
FOR UPDATE;

COMMIT;
```

### Résultat attendu

Après 5 secondes :

```text
ERROR: canceling statement due to lock timeout
```

---

#  Vérification Finale du Stock

Après l'exécution des transactions :

```sql
SELECT
    id_article,
    nom,
    stock
FROM article
WHERE id_article = 1;
```

### Vérification

Le stock doit refléter exactement :

```text
Stock Initial
- Déduction Session 1
- Déduction Session 2
= Stock Final
```

---

#  Diagnostic des Verrous Actifs

PostgreSQL fournit une vue système permettant d'inspecter les verrous.

```sql
SELECT
    a.pid,
    a.usename,
    a.state,
    a.query,
    l.locktype,
    l.mode,
    l.granted
FROM pg_stat_activity a
JOIN pg_locks l
ON a.pid = l.pid
WHERE a.datname = current_database();
```

## Informations obtenues

- PID de la session
- Utilisateur connecté
- Requête exécutée
- Type de verrou
- Mode du verrou
- État d'attribution

---

#  Détection des Blocages

Identification automatique des sessions en attente.

```sql
SELECT
    blocked.pid AS blocked_pid,
    blocked.query AS blocked_query,
    blocking.pid AS blocking_pid,
    blocking.query AS blocking_query
FROM pg_stat_activity blocked
JOIN pg_stat_activity blocking
ON blocking.pid = ANY(pg_blocking_pids(blocked.pid));
```

### Utilisation

Permet de :

- Détecter les deadlocks
- Identifier les transactions bloquantes
- Faciliter le diagnostic de performance

---

#  Test de Cohérence du Stock

Un bloc PL/pgSQL valide l'intégrité des données.

```sql
DO $$
DECLARE
    v_stock INT;
BEGIN

    SELECT stock
    INTO v_stock
    FROM article
    WHERE id_article = 1;

    IF v_stock < 0 THEN
        RAISE EXCEPTION
        'ERREUR : stock négatif détecté (%).',
        v_stock;
    END IF;

    RAISE NOTICE
    'Stock cohérent après concurrence : %',
    v_stock;

END $$;
```

### Vérifications

- Stock non négatif
- Absence de corruption des données
- Respect des règles métier

---

#  Bonnes Pratiques Recommandées

Toujours verrouiller les lignes avant modification :

```sql
SELECT stock
INTO v_stock
FROM article
WHERE id_article = NEW.id_article
FOR UPDATE;
```

Cette méthode protège contre :

- Lost Update
- Race Conditions
- Concurrence non contrôlée
- Double vente de stock

---

#  Cas d'Utilisation Réels

Ce type de test est particulièrement adapté pour :

- ERP
- Logiciels de facturation
- Gestion commerciale
- E-commerce
- Gestion d'inventaire
- Applications bancaires
- Systèmes de réservation
- Applications logistiques

---

#  Compétences Démontrées

Ce laboratoire couvre :

- Transactions PostgreSQL
- Isolation des transactions
- Verrouillage pessimiste
- Gestion des conflits concurrents
- Analyse des performances
- Diagnostic des blocages
- Sécurisation des mises à jour
- Audit des accès simultanés

---

#  Technologies Utilisées

- PostgreSQL
- SQL
- PL/pgSQL
- Transactions ACID
- Verrouillage FOR UPDATE
- pg_stat_activity
- pg_locks
- pg_blocking_pids

---

#  Résultat

À l'issue de ces tests, vous disposez d'une validation complète du comportement concurrent de votre système de gestion de stock, garantissant la cohérence des données même en présence de multiples utilisateurs exécutant des transactions simultanément.

Ce scénario constitue une base solide pour les environnements de production à forte charge transactionnelle.
