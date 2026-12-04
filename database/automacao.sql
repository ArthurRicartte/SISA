-- Arquivo para guardar as functions do nosso banco:
-- Function 1: criar a reserva de uma sala:
CREATE OR REPLACE FUNCTION efetuar_reserva(p_user_nick VARCHAR, p_cod_sala VARCHAR, p_periodo TSTZRANGE)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_usuario UUID;
    v_id_sala UUID;
    v_cod_reserva UUID;
BEGIN
    -- Busca o id do usuário:
    SELECT id_usuario INTO v_id_usuario
      FROM usuario u
     WHERE u.nick = p_user_nick;

    -- Verifica se o usuário existe:
    IF v_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Usuário "%" não encontrado no sistema, tente novamente.', p_user_nick;
    END IF;

    -- Busca o id da sala:
    SELECT id_sala INTO v_id_sala
      FROM sala s
     WHERE s.cod_sala = p_cod_sala;

    -- Verifica se a sala existe:
    IF v_id_sala IS NULL THEN
        RAISE EXCEPTION 'Sala "%" não encontrada no sistema, tente novamente.', p_cod_sala;
    END IF;
    
    -- Realizando a reserva (cria registro na tabela reserva):
    INSERT INTO reserva (id_usuario, id_sala, periodo)
    VALUES (v_id_usuario, v_id_sala, p_periodo)
    RETURNING cod_reserva INTO v_cod_reserva;

    -- Retornando o código da reserva para quem chamar a função:
    RETURN v_cod_reserva;

EXCEPTION
    -- Verifica se já existe uma reserva no período desejado:
    WHEN exclusion_violation THEN
        RAISE EXCEPTION 'Conflito de horário: A sala "%" já possui uma reserva ativa nesse período (%).', p_cod_sala, p_periodo;
END;
$$;

-- Procedure 1: cancela a reserva (se ela existir e tiver status = 'ATIVA')
CREATE OR REPLACE PROCEDURE cancelar_reserva(p_cod_reserva UUID)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status_atual status_reserva;
BEGIN
    -- Verificar se a reserva existe e se está ativa:
    SELECT status INTO v_status_atual
    FROM reserva r
    WHERE r.cod_reserva = p_cod_reserva;

    -- Caso não exista sinaliza ao usuário:
    IF v_status_atual IS NULL THEN
        RAISE EXCEPTION 'Reserva "%" não encontrada.', p_cod_reserva;
    END IF;

    -- Caso a reserva exista -> verifica se está ativa:
    IF v_status_atual <> 'ATIVA' THEN
        RAISE EXCEPTION 'Cancelamento impedido: a reserva já tem status: "%" .', v_status_atual;
    END IF;

    --Setando status da reserva:
    UPDATE reserva
    SET status = 'CANCELADA'
    WHERE cod_reserva = p_cod_reserva;

END;
$$;

-- Function 2: exibir a taxa de ocupação 
-- Consideramos que um mês tem 30 dias e que o dia tem 12 horas úteis para serem reservadas (8 às 20)
-- Tendo um total de 12 horas x 30 dias = 360 horas/mes
CREATE OR REPLACE FUNCTION taxa_ocupacao(p_cod_sala VARCHAR, p_mes INTEGER, p_ano INTEGER)
RETURNS DECIMAL(5,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_sala UUID;
    v_horas_reservadas DECIMAL;
    v_horas_totais_mes DECIMAL := 360.0; 
BEGIN
    -- Verificando se o mês é válido:
    IF p_mes < 1 OR p_mes > 12 THEN
        RAISE EXCEPTION 'Erro: mês inválido: %', p_mes;
    END IF;

    -- Buscando o id da sala com base no cod_sala
    SELECT id_sala INTO v_id_sala
    FROM sala s
    WHERE s.cod_sala = p_cod_sala;

    -- Verificando se a sala existe:
    IF v_id_sala IS NULL THEN
        RAISE EXCEPTION 'Sala "%" não existe nos registros', p_cod_sala;
    END IF;

-- Soma a duração (em horas) das reservas válidas que iniciaram naquele mês e ano
    SELECT COALESCE(
        SUM(EXTRACT(EPOCH FROM (upper(periodo) - lower(periodo))) / 3600.0),
        0
    )
    INTO v_horas_reservadas
    FROM reserva
    WHERE id_sala = v_id_sala
      AND status IN ('ATIVA', 'FINALIZADA')
      AND EXTRACT(MONTH FROM lower(periodo)) = p_mes
      AND EXTRACT(YEAR FROM lower(periodo)) = p_ano;

    -- Retorna o percentual de horas que a sala foi ocupada no mês com 2 casas decimais
    RETURN ROUND((v_horas_reservadas / v_horas_totais_mes) * 100.0, 2);
END;
$$;