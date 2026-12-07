# SISA — Sistema de Reserva de Salas e Laboratórios
Sistema de reservas de salas, feito para o projeto da disciplina de banco de dados

## 👥 Integrantes
* **Arthur Ricartte**
* **Felipe Coelho**

---

## 📌 Descrição Geral
O **SISA** é um sistema de gerenciamento e reserva de salas e laboratórios desenvolvido como um projeto para a disciplina de Banco de Dados. O projeto adota uma arquitetura em que a interface é apenas uma "casca" e todas as funcionalidades e regras de negócio estão implementadas no banco. A interface foi desenvolvida apenas para dar um suporte na vizualização das ferramentas implementadas no banco (procedures, views, triggers, etc).

---

## 🛠️ Ferramentas e Tecnologias
* **Banco de Dados:** PostgreSQL via Docker
* **Backend / Interface Web:** Python + Streamlit

---

## 📂 Estrutura do Projeto
```text
SISA/
├── app.py                              # Interface web em Streamlit
├── docker-compose.yml                  # Configuração do container PostgreSQL
├── requirements.txt                    # Dependências Python do projeto
├── LICENSE                             # Licença do repositório
├── README.md                           # Documentação do projeto
├── database/
│   ├── schema.sql                      # Extensão btree_gist, ENUMs, tabelas e constraints
│   ├── triggers.sql                    # Gatilhos de limite de reservas, duração máxima e auditoria
│   ├── views.sql                       # Views e Materialized View
│   ├── automacao.sql                   # Functions e Procedures
│   ├── roles.sql                       # Controle de privilégios e role restrita app_reservas
│   ├── carga.sql                       # Massa de dados sintéticos (+12.000 reservas)
│   └── consultas_analiticas.sql        # Consultas analíticas e comparação EXPLAIN ANALYZE
└── docs/
    ├── Diagrama_ER_conceitual.png      # Modelagem Entidade-Relacionamento Conceitual
    └── Diagrama_ER_Logico.png          # Modelagem Entidade-Relacionamento Lógica
```

---

## 📐 Modelagem de Dados

### Diagrama Entidade-Relacionamento (Conceitual)
![Diagrama ER Conceitual](docs/Diagrama_ER_conceitual.png)

### Diagrama Entidade-Relacionamento (Lógico)
![Diagrama ER Lógico](docs/Diagrama_ER_Logico.png)

---

## 🧹 Justificativa de Normalização

**Está na primeira forma normal?**
Sim, pois todas as entidades (`USER`, `SALAS`, `RECURSO`, `Reserva` e `log_reserva`) possuem chaves primárias bem definidas que identificam unicamente cada tupla. Além disso, todos os atributos armazenam apenas valores atômicos (indivisíveis)

**Está na segunda forma normal?**
Sim, O esquema encontra-se na 2FN, pois todas as tabelas já satisfazem a 1FN e possuem chaves primárias simples e indivisíveis (`ID_USER` em `USER`, `ID_SALA` em `SALAS` e `RECURSO`, `Cod_reserva` em `Reserva` e `Cod_log` em `log_reserva`). Dessa forma, todos os atributos que não são chave, dependem da chave da tabela.

**Está na terceira forma normal?**
Sim, O esquema está na Terceira Forma Normal (3FN), pois está na 1FN e na 2FN , além de não apresentar dependências funcionais transitivas entre atributos não-chave:
* **`USER (ID_USER PK)`:** Os atributos `Nome` e `NICKNAME` dependem direta e exclusivamente da chave primária `ID_USER`, não havendo dependência entre si nem atributos derivados armazenados.
* **`SALAS (ID_SALA PK)`:** O atributo `capacidade` depende unicamente da chave primária `ID_SALA`.
* **`RECURSO (ID_SALA PK/FK)`:** Em um relacionamento 1:1 com `SALAS`, todos os atributos de infraestrutura (`qtd_pc`, `Tem_projetor`, `Tem_arcondicionado` e `tem_quadro`) descrevem diretamente a sala identificada por `ID_SALA`, sem dependências transitivas entre os equipamentos.
* **`Reserva (Cod_reserva PK)`:** Os atributos `data_reserva`, `horario_inicio`, `horario_fim`, bem como as chaves estrangeiras `ID_SALA` e `ID_USER`, dependem integralmente e exclusivamente do identificador único `Cod_reserva`.
* **`log_reserva (Cod_log PK)`:** Atua como uma entidade de auditoria histórica (snapshot imutável). Os atributos registrados (`operação`, `data_hora_log`, `Cod_RESERVA`, `ID_SALA`, `ID_USER`, `data_reserva`, `horario_inicio` e `horario_fim`) dependem diretamente do evento específico identificado por `Cod_log`. Embora reproduzam o estado da reserva no instante da operação, essa estrutura preserva a integridade histórica caso a reserva original seja modificada ou removida posteriormente, não caracterizando anomalia de atualização.

---

## 🚀 Como Executar o Projeto

### 1. Subir o Banco de Dados com Docker
Na raiz do projeto, inicie o container do PostgreSQL em segundo plano:
```bash
docker compose up -d
```
* **Host:** `localhost` | **Porta:** `5432`
* **Banco:** `sisa` | **Usuário:** `admin` | **Senha:** `admin_password`

### 2. Criar as Estruturas e Popular o Banco
Conecte-se ao banco `sisa` (sugerimos que execute isso via IDE, como DBeaver ou vscode) e execute os scripts da pasta `database/` na seguinte ordem:
1. `database/schema.sql`
2. `database/triggers.sql`
3. `database/views.sql`
4. `database/automacao.sql`
5. `database/roles.sql`
6. `database/carga.sql`
7. `database/consultas_analiticas.sql` *(opcional, para consultas e demonstração `EXPLAIN ANALYZE`)*

### 3. Instalar Dependências e Rodar a Interface Streamlit
Na raiz do projeto, instale as bibliotecas listadas no `requirements.txt` e inicie a aplicação:
```bash
pip install -r requirements.txt
streamlit run app.py
```
A interface abrirá automaticamente no navegador em `http://localhost:8501`.
