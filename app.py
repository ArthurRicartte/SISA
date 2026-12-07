import streamlit as st
import psycopg2
import pandas as pd
from datetime import datetime, timedelta

st.set_page_config(page_title="SISA - Reserva de Salas", page_icon="🏫", layout="wide")

def get_conn():
    return psycopg2.connect(
        host="localhost",
        port=5432,
        dbname="sisa",
        user="admin",
        password="admin_password"
    )

def run_query(sql, params=None):
    with get_conn() as conn:
        df = pd.read_sql(sql, conn, params=params)
    for col in df.select_dtypes(include=["datetimetz"]).columns:
        df[col] = df[col].dt.tz_convert("America/Recife").dt.strftime("%Y-%m-%d %H:%M")
    return df

def carregar_salas():
    return run_query("""
        SELECT s.cod_sala, s.capacidade_dezena, COALESCE(ft.quantidade_pc, 0) AS pcs
        FROM sala s
        LEFT JOIN ficha_tecnica ft ON ft.id_sala = s.id_sala
        ORDER BY s.cod_sala;
    """)

st.title("🏫 SISA — Sistema de Reserva de Salas e Laboratórios")

df_salas = carregar_salas()
opcoes_salas = {
    f"{row['cod_sala']} (Cap: {row['capacidade_dezena']} | PCs: {row['pcs']})": row["cod_sala"]
    for _, row in df_salas.iterrows()
}

aba1, aba2, aba3, aba4 = st.tabs([
    "📅 Efetuar / Cancelar Reserva",
    "📋 Views & Agenda",
    "📊 Ocupação Mensal",
    "🛡️ Auditoria (Triggers)"
])

# --- ABA 1: FUNCTION efetuar_reserva & PROCEDURE cancelar_reserva ---
with aba1:
    col1, col2 = st.columns(2)

    with col1:
        st.subheader("Nova Reserva")
        with st.form("form_reserva"):
            nick = st.text_input("Nick do Usuário", value="Arthur_ricartte")
            
            sala_label = st.selectbox(
                "Selecione a Sala",
                options=list(opcoes_salas.keys())
            )
            sala = opcoes_salas[sala_label]

            data = st.date_input("Data da Reserva")

            c_hora, c_dur = st.columns(2)
            horarios_disponiveis = [f"{h:02d}:00" for h in range(8, 21)]
            hora_ini_str = c_hora.selectbox("Hora de Início", options=horarios_disponiveis, index=2)
            
            horas_add = c_dur.number_input(
                "Duração (horas)",
                min_value=1,
                max_value=10,
                value=2,
                step=1
            )

            submitted = st.form_submit_button("Reservar Sala")

            if submitted:
                dt_ini = datetime.strptime(f"{data} {hora_ini_str}", "%Y-%m-%d %H:%M")
                dt_fim = dt_ini + timedelta(hours=int(horas_add))
                periodo = f"[{dt_ini.strftime('%Y-%m-%d %H:%M:%S')}-03, {dt_fim.strftime('%Y-%m-%d %H:%M:%S')}-03)"
                
                try:
                    with get_conn() as conn:
                        with conn.cursor() as cur:
                            cur.execute("SELECT efetuar_reserva(%s, %s, %s::tstzrange);", (nick, sala, periodo))
                            cod = cur.fetchone()[0]
                    st.success(f"Reserva criada na **{sala}** ({hora_ini_str} às {dt_fim.strftime('%H:%M')})!\n\nCódigo: `{cod}`")
                except Exception as e:
                    msg = getattr(getattr(e, "diag", None), "message_primary", None) or str(e).splitlines()[0]
                    st.error(f"ERROR: {msg}")

    with col2:
        st.subheader("Cancelar Reserva")
        with st.form("form_cancelar"):
            cod_cancelar = st.text_input("UUID da Reserva (cod_reserva)")
            cancel_sub = st.form_submit_button("Cancelar Reserva")

            if cancel_sub and cod_cancelar.strip():
                try:
                    with get_conn() as conn:
                        with conn.cursor() as cur:
                            cur.execute("CALL cancelar_reserva(%s::uuid);", (cod_cancelar.strip(),))
                    st.warning(f"Reserva `{cod_cancelar}` cancelada com sucesso!")
                except Exception as e:
                    msg = getattr(getattr(e, "diag", None), "message_primary", None) or str(e).splitlines()[0]
                    st.error(f"ERROR: {msg}")

# --- ABA 2: VIEWS ---
with aba2:
    st.subheader("Agenda do Dia")
    st.dataframe(run_query("SELECT * FROM v_agenda_dia;"), use_container_width=True)

    st.subheader("Últimas Reservas por Usuário")
    st.dataframe(run_query("SELECT * FROM v_reservas_usuario;"), use_container_width=True)

# --- ABA 3: MATERIALIZED VIEW & FUNCTION taxa_ocupacao ---
with aba3:
    st.subheader("Consultar Taxa de Ocupação Pontual")
    c1, c2, c3 = st.columns(3)
    s_taxa_label = c1.selectbox("Sala", options=list(opcoes_salas.keys()), key="s_taxa")
    s_taxa = opcoes_salas[s_taxa_label]
    m_taxa = c2.number_input("Mês", min_value=1, max_value=12, value=12)
    a_taxa = c3.number_input("Ano", min_value=2025, max_value=2030, value=2026)

    if st.button("Calcular Taxa"):
        try:
            df_taxa = run_query("SELECT taxa_ocupacao(%s, %s, %s) AS taxa_percentual;", (s_taxa, int(m_taxa), int(a_taxa)))
            st.metric(label=f"Ocupação de {s_taxa} ({m_taxa:02d}/{a_taxa})", value=f"{df_taxa['taxa_percentual'][0]}%")
        except Exception as e:
            msg = getattr(getattr(e, "diag", None), "message_primary", None) or str(e).splitlines()[0]
            st.error(f"ERROR: {msg}")

    st.divider()
    with st.container(horizontal=True, vertical_alignment="center"):
        st.subheader("Consolidado Mensal", width="content")
        atualizar_mv = st.button("🔄 Atualizar Consolidado")

    if atualizar_mv:
        try:
            conn = get_conn()
            conn.autocommit = True
            with conn.cursor() as cur:
                cur.execute("REFRESH MATERIALIZED VIEW CONCURRENTLY mv_ocupacao_mensal;")
            conn.close()
            st.success("Consolidado mensal atualizado!")
        except Exception as e:
            msg = getattr(getattr(e, "diag", None), "message_primary", None) or str(e).splitlines()[0]
            st.error(f"ERROR: {msg}")

    st.dataframe(
        run_query("SELECT * FROM mv_ocupacao_mensal ORDER BY ano DESC, mes DESC, cod_sala ASC;"),
        use_container_width=True
    )

# --- ABA 4: AUDITORIA (TRIGGER) ---
with aba4:
    st.subheader("Últimos Registros de Auditoria")
    if st.button("Atualizar Logs"):
        st.rerun()
    st.dataframe(
        run_query("SELECT cod_log, cod_reserva, operacao, status, periodo, data_hora_log FROM log_reserva ORDER BY data_hora_log DESC LIMIT 25;"),
        use_container_width=True
    )