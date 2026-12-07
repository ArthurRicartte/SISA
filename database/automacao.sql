-- Arquivo para guardar as functions do nosso banco:
-- Function 1: criar a reserva de uma sala:
CREATE OR REPLACE FUNCTION efetuar_reserva(p_user_nick VARCHAR, p_cod_sala VARCHAR, p_periodo TSTZRANGE)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_id_usuario UUID;
    v_id_sala UUID;
    v_cod_reserva UUID;
BEGIN
    SELECT id_usuario INTO v_id_usuario
      FROM usuario u
     WHERE u.nick = p_user_nick;

    IF v_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Usuário "%" não encontrado no sistema, tente novamente.', p_user_nick;
    END IF;

    SELECT id_sala INTO v_id_sala
      FROM sala s
     WHERE s.cod_sala = p_cod_sala;

    IF v_id_sala IS NULL THEN
        RAISE EXCEPTION 'Sala "%" não encontrada no sistema, tente novamente.', p_cod_sala;
    END IF;
    
    INSERT INTO reserva (id_usuario, id_sala, periodo)
    VALUES (v_id_usuario, v_id_sala, p_periodo)
    RETURNING cod_reserva INTO v_cod_reserva;

    RETURN v_cod_reserva;

EXCEPTION
    WHEN exclusion_violation THEN
        RAISE EXCEPTION 'Conflito de horário: A sala "%" já possui uma reserva ativa nesse período (%).', p_cod_sala, p_periodo;
END;
$$;

-- Procedure 1: cancela a reserva (se ela existir e tiver status = 'ATIVA')
CREATE OR REPLACE PROCEDURE cancelar_reserva(p_cod_reserva UUID)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_status_atual status_reserva;
BEGIN
    SELECT status INTO v_status_atual
    FROM reserva r
    WHERE r.cod_reserva = p_cod_reserva;

    IF v_status_atual IS NULL THEN
        RAISE EXCEPTION 'Reserva "%" não encontrada.', p_cod_reserva;
    END IF;

    IF v_status_atual <> 'ATIVA' THEN
        RAISE EXCEPTION 'Cancelamento impedido: a reserva já tem status: "%" .', v_status_atual;
    END IF;

    UPDATE reserva
    SET status = 'CANCELADA'
    WHERE cod_reserva = p_cod_reserva;
END;
$$;

-- Function 2: exibir a taxa de ocupação
CREATE OR REPLACE FUNCTION taxa_ocupacao(p_cod_sala VARCHAR, p_mes INTEGER, p_ano INTEGER)
RETURNS DECIMAL(5,2)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_id_sala UUID;
    v_horas_reservadas DECIMAL;
    v_horas_totais_mes DECIMAL := 360.0; 
BEGIN
    IF p_mes < 1 OR p_mes > 12 THEN
        RAISE EXCEPTION 'Erro: mês inválido: %', p_mes;
    END IF;

    SELECT id_sala INTO v_id_sala
    FROM sala s
    WHERE s.cod_sala = p_cod_sala;

    IF v_id_sala IS NULL THEN
        RAISE EXCEPTION 'Sala "%" não existe nos registros', p_cod_sala;
    END IF;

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

    RETURN ROUND((v_horas_reservadas / v_horas_totais_mes) * 100.0, 2);
END;
$$;