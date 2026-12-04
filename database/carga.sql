-- Limpa apenas os dados anteriores mantendo tabelas, triggers e views intactos
TRUNCATE TABLE log_reserva, reserva, ficha_tecnica, sala, usuario RESTART IDENTITY CASCADE;

-- Cria 50 usuários de teste
INSERT INTO usuario (nome, nick)
SELECT 'Usuario ' || gs, 'user_' || gs
FROM generate_series(1, 50) AS gs;

-- Cria 30 salas de teste (incluindo 'CI-' e 'ci-' para a Consulta 3)
INSERT INTO sala (cod_sala, capacidade_dezena)
SELECT
    CASE
        WHEN gs <= 10 THEN 'CI-' || (100 + gs)
        WHEN gs <= 20 THEN 'ci-lab-' || gs
        ELSE 'MULT-' || (200 + gs)
    END,
    ((gs % 5) + 2) * 10
FROM generate_series(1, 30) AS gs;

-- Popula ficha_tecnica com características variadas (nem tudo TRUE)
INSERT INTO ficha_tecnica (id_sala, quantidade_pc, tem_projetor, ar_funciona, tem_lousa)
SELECT
    s.id_sala,
    CASE
        WHEN s.cod_sala LIKE 'MULT-%' THEN 0
        ELSE ((rn % 4) + 1) * 10
    END AS quantidade_pc,
    (rn % 3 <> 0) AS tem_projetor,   -- ~67% TRUE, ~33% FALSE
    (rn % 4 <> 0) AS ar_funciona,    -- ~75% TRUE, ~25% FALSE
    (rn % 5 <> 0) AS tem_lousa       -- ~80% TRUE, ~20% FALSE
FROM (
    SELECT id_sala, cod_sala, ROW_NUMBER() OVER (ORDER BY cod_sala) AS rn
    FROM sala
) s;

-- Insere 12.000 reservas base em horário comercial (08h-20h) cobrindo 2025 e 2026
INSERT INTO reserva (id_usuario, id_sala, periodo, status)
SELECT
    (SELECT id_usuario FROM usuario ORDER BY random() + (gs * 0) LIMIT 1),
    s.id_sala,
    tstzrange(
        TIMESTAMPTZ '2025-01-01 08:00:00-03'
            + (((gs / 30) / 4) * INTERVAL '5 days')
            + (((gs / 30) % 4) * INTERVAL '3 hours'),
        TIMESTAMPTZ '2025-01-01 08:00:00-03'
            + (((gs / 30) / 4) * INTERVAL '5 days')
            + (((gs / 30) % 4) * INTERVAL '3 hours')
            + INTERVAL '2 hours',
        '[)'
    ),
    CASE
        WHEN random() < 0.70 THEN 'FINALIZADA'::status_reserva
        WHEN random() < 0.85 THEN 'ATIVA'::status_reserva
        ELSE 'CANCELADA'::status_reserva
    END
FROM generate_series(1, 12000) AS gs
JOIN (
    SELECT id_sala, ROW_NUMBER() OVER (ORDER BY cod_sala) - 1 AS idx, COUNT(*) OVER () AS total
    FROM sala
) s ON s.idx = (gs % s.total);

-- Garante que essas 5 salas tenham mais reservas em 2026 do que qualquer sala 'ci%' em 2025
INSERT INTO reserva (id_usuario, id_sala, periodo, status)
SELECT
    (SELECT id_usuario FROM usuario ORDER BY random() + (gs * 0) LIMIT 1),
    s.id_sala,
    tstzrange(
        TIMESTAMPTZ '2026-01-02 08:00:00-03'
            + (((gs / 5) / 4) * INTERVAL '1 day')
            + (((gs / 5) % 4) * INTERVAL '3 hours'),
        TIMESTAMPTZ '2026-01-02 08:00:00-03'
            + (((gs / 5) / 4) * INTERVAL '1 day')
            + (((gs / 5) % 4) * INTERVAL '3 hours')
            + INTERVAL '2 hours',
        '[)'
    ),
    'FINALIZADA'::status_reserva
FROM generate_series(1, 1500) AS gs
JOIN (
    SELECT id_sala, ROW_NUMBER() OVER (ORDER BY cod_sala) - 1 AS idx
    FROM sala
    WHERE cod_sala IN ('CI-101', 'CI-102', 'CI-103', 'CI-104', 'CI-105')
) s ON s.idx = (gs % 5)
ON CONFLICT DO NOTHING;

-- Atualiza a Materialized View e as estatísticas para o EXPLAIN ANALYZE
REFRESH MATERIALIZED VIEW mv_ocupacao_mensal;
ANALYZE reserva;
ANALYZE sala;
ANALYZE usuario;
ANALYZE ficha_tecnica;