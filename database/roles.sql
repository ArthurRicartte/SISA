
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_reservas') THEN
        CREATE ROLE app_reservas LOGIN PASSWORD 'app_reservas_pwd';
    END IF;
END
$$;

ALTER ROLE app_reservas NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT;

GRANT CONNECT ON DATABASE sisa TO app_reservas;
GRANT USAGE ON SCHEMA public TO app_reservas;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM app_reservas;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM app_reservas;

GRANT SELECT ON
    v_agenda_dia,
    v_reservas_usuario,
    mv_ocupacao_mensal
TO app_reservas;

GRANT EXECUTE ON FUNCTION
    efetuar_reserva(VARCHAR, VARCHAR, TSTZRANGE),
    taxa_ocupacao(VARCHAR, INTEGER, INTEGER)
TO app_reservas;

GRANT EXECUTE ON PROCEDURE
    cancelar_reserva(UUID)
TO app_reservas;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    REVOKE ALL ON TABLES FROM app_reservas;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    REVOKE ALL ON FUNCTIONS FROM app_reservas;