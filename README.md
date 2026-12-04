# SISA
Sistema de reservas de salas, feito para o projeto da disciplina de banco de dados

## Ordem de Execução dos Scripts SQL

Para configurar o banco de dados **SISA** do zero no PostgreSQL (via DBeaver ou `psql`), execute os scripts na sequência exata abaixo para respeitar as dependências entre tabelas, gatilhos, visões e carga de dados:

| Ordem | Arquivo | Descrição |
| :---: | :--- | :--- |
| **1** | `schema.sql` | Habilita a extensão `btree_gist`, cria os tipos `ENUM` (`status_reserva`, `tipo_operacao`) e as tabelas base (`usuario`, `sala`, `ficha_tecnica`, `reserva`, `log_reserva`) com suas respectivas constraints e exclusão de conflito de horário (`EXCLUDE USING gist`). |
| **2** | `triggers.sql` | Cria e vincula à tabela `reserva` os gatilhos de validação de regras de negócio (máximo de 3 reservas ativas futuras por usuário e duração máxima de 2 horas) e auditoria automática em `log_reserva`. |
| **3** | `automacao.sql` | Cria as funções (`efetuar_reserva`, `taxa_ocupacao`) e o procedimento armazenado (`cancelar_reserva`). |
| **4** | `views.sql` | Cria as views (`v_agenda_dia`, `v_reservas_usuario`) e a materialized view (`mv_ocupacao_mensal`) com seu índice único. |
| **5** | `carga.sql` | Limpa dados anteriores, popula o banco com 50 usuários, 30 salas com fichas técnicas variadas e ~13.200 reservas (acionando a auditoria automaticamente), além de executar `REFRESH MATERIALIZED VIEW` e `ANALYZE`. |
| **6** | `consultas_analiticas.sql` | Contém as 5 consultas analíticas do sistema (executar individualmente com `Ctrl + Enter` no DBeaver ou utilizar com `EXPLAIN (ANALYZE, BUFFERS)` nos testes de índice). |

> **Nota para testes de desempenho (`EXPLAIN ANALYZE`):** Após rodar até o passo **5**, o banco já está populado e com as estatísticas atualizadas (`ANALYZE`) no estado base (sem índices secundários extras), pronto para coletar os planos de execução **Antes** e **Depois** da criação dos índices nas Consultas 2 e 3.
