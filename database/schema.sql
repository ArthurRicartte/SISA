-- Extensão que permite avaliar se as reservas estão sendo feitas no mesmo horário:
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- Criando enum's para reserva e operacao
CREATE TYPE status_reserva AS ENUM ('ATIVA', 'CANCELADA', 'FINALIZADA');
CREATE TYPE tipo_operacao AS ENUM ('INSERCAO', 'ALTERACAO', 'CANCELAMENTO', 'EXCLUSAO');

-- Criando tabelas básicas:

-- Usuários do sistema:
CREATE TABLE usuario (
    id_usuario UUID DEFAULT gen_random_uuid(),
    nome VARCHAR(100) NOT NULL,
    nick VARCHAR(50) NOT NULL,
    CONSTRAINT pk_usuario PRIMARY KEY (id_usuario),
    CONSTRAINT uni_nick UNIQUE (nick)
);

-- Salas e laboratórios:
CREATE TABLE sala(
    id_sala UUID DEFAULT gen_random_uuid(),
    capacidade_dezena INTEGER NOT NULL,
    cod_sala VARCHAR(30) NOT NULL,

    CONSTRAINT pk_sala PRIMARY KEY (id_sala),
    CONSTRAINT check_capacidade CHECK (capacidade_dezena > 0),
    CONSTRAINT uni_sala_codigo UNIQUE (cod_sala)
);

-- Ficha técnica de uma sala:
CREATE TABLE ficha_tecnica(
    id_sala UUID NOT NULL,
    quantidade_pc INTEGER NOT NULL DEFAULT 0,
    tem_projetor BOOLEAN NOT NULL DEFAULT FALSE,
    ar_funciona BOOLEAN NOT NULL DEFAULT FALSE,
    tem_lousa BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT pk_ficha PRIMARY KEY (id_sala),
    CONSTRAINT fk_ficha_sala FOREIGN KEY (id_sala)
        REFERENCES sala(id_sala)
        ON DELETE CASCADE,
    CONSTRAINT check_qtd_pc CHECK (quantidade_pc >= 0)
);

-- Reservas:
CREATE TABLE reserva(
    cod_reserva UUID DEFAULT gen_random_uuid(),
    id_usuario UUID NOT NULL,
    id_sala UUID NOT NULL,
    periodo TSTZRANGE NOT NULL,
    status status_reserva NOT NULL DEFAULT 'ATIVA',

    CONSTRAINT pk_reserva PRIMARY KEY (cod_reserva),
    CONSTRAINT fk_reserva_sala
        FOREIGN KEY (id_sala)
        REFERENCES sala (id_sala)
        ON DELETE RESTRICT,
    CONSTRAINT fk_reserva_usuario
        FOREIGN KEY (id_usuario)
        REFERENCES usuario (id_usuario)
        ON DELETE RESTRICT,
    CONSTRAINT check_periodo_valido 
    CHECK (upper(periodo) > lower(periodo)),
    CONSTRAINT sem_conflito
        EXCLUDE USING gist (
            id_sala WITH =,
            periodo WITH &&
        )
        WHERE (status = 'ATIVA')
);

-- Tabela que armazena todo o histórico de operações feitas com a reserva:
CREATE TABLE log_reserva(
    cod_log UUID DEFAULT gen_random_uuid(),
    cod_reserva UUID,
    id_usuario UUID NOT NULL,
    id_sala UUID NOT NULL,
    periodo TSTZRANGE NOT NULL,
    status status_reserva NOT NULL,
    operacao tipo_operacao NOT NULL,
    data_hora_log TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT pk_log_reserva PRIMARY KEY (cod_log),
    CONSTRAINT fk_log_reserva
        FOREIGN KEY (cod_reserva)
        REFERENCES reserva (cod_reserva)
        ON DELETE SET NULL
);