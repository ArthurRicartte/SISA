-- Arquivo para as consultas

-- Consulta 1: salas com a infraestrutura mais completa (tem ar, projetor, lousa)
SELECT s.cod_sala, s.capacidade_dezena, ft.quantidade_pc
FROM sala s
JOIN ficha_tecnica ft ON ft.id_sala = s.id_sala
WHERE ft.tem_projetor = TRUE
  AND ft.ar_funciona = TRUE
  AND ft.tem_lousa = TRUE
ORDER BY s.capacidade_dezena DESC, ft.quantidade_pc DESC;

-- Consulta 2: Listar o código, a capacidade e o total de reserva válidas das salas mais visitadas de 2026
SELECT s.cod_sala, s.capacidade_dezena, COUNT(r.cod_reserva) AS total_reservas_2026
FROM sala s
JOIN reserva r ON s.id_sala = r.id_sala
WHERE r.status IN ('ATIVA', 'FINALIZADA')
AND EXTRACT (YEAR FROM lower(r.periodo)) = 2026
GROUP BY s.cod_sala, s.capacidade_dezena
HAVING COUNT(r.cod_reserva) >= 10
ORDER BY total_reservas_2026 DESC;

/*Consulta 3: Listando o código, a capacidade e a quantidade de reservas das salas que tem código que começa com 'ci' (ignorando maiúsculas e minúsculas)
e que tiveram em 2026 uma quantidade de reservas válidas maior do que todas as salas de código que começa com 'ci' 'ci' em 2025 (ignorando maiúsculas e minúsculas)
*/
SELECT
    s.cod_sala,
    s.capacidade_dezena,
    COUNT(r26.cod_reserva) AS total_reservas_2026
FROM sala s
JOIN reserva r26 ON r26.id_sala = s.id_sala
WHERE s.cod_sala ILIKE 'ci%'
  AND r26.status IN ('ATIVA', 'FINALIZADA')
  AND EXTRACT(YEAR FROM lower(r26.periodo)) = 2026
GROUP BY s.id_sala, s.cod_sala, s.capacidade_dezena
HAVING COUNT(r26.cod_reserva) > ALL (
    SELECT COUNT(r25.cod_reserva)
    FROM sala s25
    JOIN reserva r25 ON r25.id_sala = s25.id_sala
    WHERE s25.cod_sala ILIKE 'ci%'
      AND r25.status IN ('ATIVA', 'FINALIZADA')
      AND EXTRACT(YEAR FROM lower(r25.periodo)) = 2025
    GROUP BY s25.id_sala
)
ORDER BY total_reservas_2026 DESC;

-- Consulta 4: Utiliza with para armazenas informações sobre o usuáros e suas tentativas de reservas + consulta sobre as reservas salvas:
WITH resumo_usuarios AS (
    SELECT
        u.id_usuario,
        u.nome,
        u.nick,
        COUNT(r.cod_reserva) AS total_solicitacoes,
        COUNT(*) FILTER (WHERE r.status IN ('ATIVA', 'FINALIZADA')) AS reservas_validas,
        COUNT(*) FILTER (WHERE r.status = 'CANCELADA') AS reservas_canceladas
    FROM usuario u
    LEFT JOIN reserva r ON r.id_usuario = u.id_usuario
    GROUP BY u.id_usuario, u.nome, u.nick
)
SELECT
    nome,
    nick,
    total_solicitacoes,
    reservas_validas,
    reservas_canceladas,
    ROUND((reservas_canceladas * 1.0 / total_solicitacoes) * 100.0, 2) AS taxa_cancelamento_percentual
FROM resumo_usuarios
WHERE total_solicitacoes > 0;

-- Consulta 5: Ranking feito com OVER das salas mais reservadas.
SELECT
    s.cod_sala,
    s.capacidade_dezena,
    COUNT(r.cod_reserva) AS total_reservas,
    RANK() OVER (ORDER BY COUNT(r.cod_reserva) DESC) AS posicao_ranking
FROM sala s
LEFT JOIN reserva r
       ON r.id_sala = s.id_sala
      AND r.status IN ('ATIVA', 'FINALIZADA')
GROUP BY s.id_sala, s.cod_sala, s.capacidade_dezena
--Ordena as posições do ranking de forma ascendente pq o primeiro lugar tem mais reservas
ORDER BY posicao_ranking ASC, s.cod_sala ASC; 

-- Consulta 6: Comparação EXPLAIN ANALYZE (antes × depois do índice)
-- PASSO 1 — Capturar o estado "ANTES" (sem índice)

EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT COUNT(*) FROM reserva
WHERE id_usuario = (SELECT id_usuario FROM usuario LIMIT 1)
  AND status = 'ATIVA'
  AND upper(periodo) > now()
  AND cod_reserva <> gen_random_uuid();

-- PASSO 2 — Intervenção: criar os índices (fora de transação)

CREATE INDEX IF NOT EXISTS idx_reserva_usuario_status_periodo
    ON reserva (id_usuario, status)
    INCLUDE (periodo);

CREATE INDEX IF NOT EXISTS idx_reserva_ativas_futuras
    ON reserva (id_usuario, upper(periodo))
    WHERE status = 'ATIVA';

ANALYZE reserva;

-- Capturar o estado "DEPOIS" (com índice + estatísticas atualizadas)

EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT COUNT(*) FROM reserva
WHERE id_usuario = (SELECT id_usuario FROM usuario LIMIT 1)
  AND status = 'ATIVA'
  AND upper(periodo) > now()
  AND cod_reserva <> gen_random_uuid();