-- Arquivo para os gatilhos:

--Gatilho 1: Verifica se o usuário tem mais que 3 reservas ativas futuras:
CREATE OR REPLACE FUNCTION validar_limite_reservas()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_qtd_ativas INTEGER;
BEGIN
    IF (NEW.status = 'ATIVA') THEN
        SELECT COUNT(*)
        INTO v_qtd_ativas 
        FROM reserva r
        WHERE id_usuario = NEW.id_usuario
        AND status = 'ATIVA'
        AND upper(periodo) > now()
        AND cod_reserva <> NEW.cod_reserva;

        -- Verificar se ultrapassou o limite de 3 reservas ativas:
        IF v_qtd_ativas >= 3 THEN
        RAISE EXCEPTION 'Limite atingido: O usuário já possui % reservas ativas futuras (máximo permitido: 3).', v_qtd_ativas;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

-- Vinculando o gatilho de limite de reserva a tabela reserva:
CREATE OR REPLACE TRIGGER trg_validar_limite_reservas
BEFORE INSERT OR UPDATE ON reserva
FOR EACH ROW
EXECUTE FUNCTION validar_limite_reservas();


-- Gatilho 2: Verifica se o período da reserva é no máximo de 2 horas:
CREATE OR REPLACE FUNCTION validar_duracao_reserva()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_duracao INTERVAL;
BEGIN
    IF (NEW.status = 'ATIVA') THEN
        v_duracao := upper(NEW.periodo) - lower(NEW.periodo);

        IF (v_duracao > INTERVAL '2 hours') THEN
            RAISE EXCEPTION 'Regra de negócio violada: A duração máxima permitida por reserva é de 2 horas (solicitado: %).', v_duracao;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

-- Linkar o gatilho à tabela de reservas
CREATE OR REPLACE TRIGGER trg_validar_duracao_reserva
BEFORE INSERT OR UPDATE ON reserva
FOR EACH ROW
EXECUTE FUNCTION validar_duracao_reserva();

-- Gatilho 3: auditoria para log_reserva:
-- Gatilho 3: Auditoria automática de todas as operações na tabela reserva
CREATE OR REPLACE FUNCTION auditar_reserva()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_operacao tipo_operacao;
BEGIN

    -- Cada bloco de if vai verificar o tipo de operação que está sendo feita e montar a tupla para log_reserva
    IF (TG_OP = 'INSERT') THEN
        v_operacao := 'INSERCAO';
        INSERT INTO log_reserva (
            cod_reserva, id_usuario, id_sala, periodo, status, operacao
        ) VALUES (
            NEW.cod_reserva, NEW.id_usuario, NEW.id_sala, NEW.periodo, NEW.status, v_operacao
        );
        RETURN NEW;

    ELSIF (TG_OP = 'UPDATE') THEN
        -- Classifica como CANCELAMENTO se o status mudou para 'CANCELADA'
        IF (OLD.status = 'ATIVA' AND NEW.status = 'CANCELADA') THEN
            v_operacao := 'CANCELAMENTO';
        ELSE
            v_operacao := 'ALTERACAO';
        END IF;

        INSERT INTO log_reserva (
            cod_reserva, id_usuario, id_sala, periodo, status, operacao
        ) VALUES (
            NEW.cod_reserva, NEW.id_usuario, NEW.id_sala, NEW.periodo, NEW.status, v_operacao
        );
        RETURN NEW;

    ELSIF (TG_OP = 'DELETE') THEN
        v_operacao := 'EXCLUSAO';
        -- Passa NULL em cod_reserva pois o registro já foi removido de reserva
        INSERT INTO log_reserva (
            cod_reserva, id_usuario, id_sala, periodo, status, operacao
        ) VALUES (
            NULL, OLD.id_usuario, OLD.id_sala, OLD.periodo, OLD.status, v_operacao
        );
        RETURN OLD;
    END IF;

    RETURN NULL;
END;
$$;

-- Linkar o gatilho de auditoria à tabela reserva
CREATE OR REPLACE TRIGGER trg_auditar_reserva
AFTER INSERT OR UPDATE OR DELETE ON reserva
FOR EACH ROW
EXECUTE FUNCTION auditar_reserva();