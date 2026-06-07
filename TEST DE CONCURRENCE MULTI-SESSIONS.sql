/* =========================================================
   TEST DE CONCURRENCE MULTI-SESSIONS
   Vérification du verrouillage FOR UPDATE
========================================================= */

-----------------------------------------------------------
-- SESSION 1
-----------------------------------------------------------

BEGIN;

SELECT *
FROM article
WHERE id_article = 1
FOR UPDATE;

-- Le stock est maintenant verrouillé
-- Ne pas faire COMMIT immédiatement

UPDATE article
SET stock = stock - 5
WHERE id_article = 1;

-- Simuler un traitement long
SELECT pg_sleep(30);

COMMIT;


-----------------------------------------------------------
-- SESSION 2 (Lancer pendant que SESSION 1 dort)
-----------------------------------------------------------

BEGIN;

SELECT *
FROM article
WHERE id_article = 1
FOR UPDATE;

-- Cette requête attendra la libération
-- du verrou détenu par SESSION 1

UPDATE article
SET stock = stock - 2
WHERE id_article = 1;

COMMIT;


-----------------------------------------------------------
-- SESSION 3 (Lecture simple)
-----------------------------------------------------------

SELECT *
FROM article
WHERE id_article = 1;


-----------------------------------------------------------
-- TEST DE VERROUILLAGE AVEC TIMEOUT
-----------------------------------------------------------

BEGIN;

SET LOCAL lock_timeout = '5s';

SELECT *
FROM article
WHERE id_article = 1
FOR UPDATE;

COMMIT;


-----------------------------------------------------------
-- VÉRIFICATION FINALE
-----------------------------------------------------------

SELECT
    id_article,
    nom,
    stock
FROM article
WHERE id_article = 1;


-----------------------------------------------------------
-- DIAGNOSTIC DES VERROUS ACTIFS
-----------------------------------------------------------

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


-----------------------------------------------------------
-- DÉTECTION DES BLOQUAGES
-----------------------------------------------------------

SELECT
    blocked.pid AS blocked_pid,
    blocked.query AS blocked_query,
    blocking.pid AS blocking_pid,
    blocking.query AS blocking_query
FROM pg_stat_activity blocked
JOIN pg_stat_activity blocking
ON blocking.pid = ANY(pg_blocking_pids(blocked.pid));


-----------------------------------------------------------
-- TEST DE COHÉRENCE DU STOCK
-----------------------------------------------------------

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