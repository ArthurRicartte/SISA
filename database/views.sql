-- Arquivo para as views:


-- View 1: Listar a agenda do dia de uma sala:
-- 1. View: Agenda do dia (reservas ativas da data corrente)
CREATE OR REPLACE VIEW v_agenda_dia AS
SELECT
    r.cod_reserva,
    s.cod_sala,
    s.capacidade_dezena,
    ft.quantidade_pc,
    ft.tem_projetor,
    ft.ar_funciona,
    u.nome AS responsavel,
    u.nick,
    lower(r.periodo) AS inicio,
    upper(r.periodo) AS fim,
    r.status
FROM reserva r
JOIN sala s ON s.id_sala = r.id_sala
JOIN ficha_tecnica ft ON ft.id_sala = s.id_sala
JOIN usuario u ON u.id_usuario = r.id_usuario
WHERE r.status = 'ATIVA'
  AND lower(r.periodo)::date = CURRENT_DATE
ORDER BY s.cod_sala, lower(r.periodo);

-- View 2: listar as reservas dos usuários:
CREATE OR REPLACE VIEW v_reservas_usuario AS
SELECT
    u.id_usuario,
    u.nick,
    u.nome AS nome_usuario,
    r.cod_reserva,
    s.cod_sala,
    lower(r.periodo) AS inicio,
    upper(r.periodo) AS fim,
    ROUND(EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 3600.0, 1) AS duracao_horas,
    r.status
FROM reserva r
JOIN usuario u ON u.id_usuario = r.id_usuario
JOIN sala s ON s.id_sala = r.id_sala
ORDER BY u.nick, lower(r.periodo) DESC;

--Materialized view: ocupação mensal de cada sala:

-- Como o materialized view é uma tabela física, tem que apagar o resgistro antigo (se ele existir) 
DROP MATERIALIZED VIEW IF EXISTS mv_ocupacao_mensal;

CREATE MATERIALIZED VIEW mv_ocupacao_mensal AS
SELECT
    s.id_sala,
    s.cod_sala,
    s.capacidade_dezena,
    EXTRACT(YEAR FROM lower(r.periodo))::INTEGER AS ano,
    EXTRACT(MONTH FROM lower(r.periodo))::INTEGER AS mes,
    COUNT(r.cod_reserva) AS total_reservas,
    ROUND(
        COALESCE(SUM(EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 3600.0), 0),
        1
    ) AS total_horas_ocupadas,
    ROUND(
        (COALESCE(SUM(EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 3600.0), 0) / 360.0) * 100.0,
        2
    ) AS taxa_ocupacao_percentual
FROM sala s
LEFT JOIN reserva r
       ON r.id_sala = s.id_sala
      AND r.status IN ('ATIVA', 'FINALIZADA')
GROUP BY
    s.id_sala,
    s.cod_sala,
    s.capacidade_dezena,
    EXTRACT(YEAR FROM lower(r.periodo)),
    EXTRACT(MONTH FROM lower(r.periodo))
ORDER BY ano DESC, mes DESC, s.cod_sala;

-- Índice único na Materialized View (permite usar REFRESH MATERIALIZED VIEW CONCURRENTLY)
CREATE UNIQUE INDEX idx_mv_ocupacao_mensal_unico
    /*Essa linha serve para indicar qual será a indexação das tuplas de mv_ocupacao_mensal, tornando o comparativo 
    entre tuplas na hora de analisar se a ocupação mensal mudou de uma forma mais direta, já que só teremos uma sala no mês e no ano
    */
    ON mv_ocupacao_mensal (id_sala, ano, mes);