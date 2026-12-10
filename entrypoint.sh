#!/usr/bin/env bash
#
# Arranca el escritorio y los servicios: Xvfb -> openbox/tint2 -> x11vnc -> noVNC.
# Si un componente crítico se cae, el contenedor se detiene (así no queda
# "medio vivo" mostrando una pantalla congelada).
#
set -euo pipefail

DISPLAY="${DISPLAY:-:1}"
SCREEN_GEOMETRY="${SCREEN_GEOMETRY:-1280x800x24}"
VNC_PORT="${VNC_PORT:-5900}"
NOVNC_PORT="${NOVNC_PORT:-8006}"
VNC_PASSWORD="${VNC_PASSWORD:-}"
NOVNC_WEB="/usr/share/novnc"

export DISPLAY

log()  { printf '\033[1;36m[pc-virtual]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[pc-virtual]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[pc-virtual]\033[0m %s\n' "$*" >&2; exit 1; }

[ -f "$NOVNC_WEB/vnc.html" ] || die "No encuentro noVNC en $NOVNC_WEB (¿falta el paquete?)."

mkdir -p "$HOME/.vnc"

# --- Contraseña de VNC -------------------------------------------------------
if [ -z "$VNC_PASSWORD" ]; then
    VNC_PASSWORD="$(tr -dc 'A-Za-z0-9' < /dev/urandom 2>/dev/null | head -c 8 || true)"
    warn "VNC_PASSWORD vacía: generé una temporal -> $VNC_PASSWORD"
fi
# El protocolo VNC usa como máximo 8 caracteres de la contraseña.
if [ "${#VNC_PASSWORD}" -gt 8 ]; then
    warn "VNC solo usa los primeros 8 caracteres de la contraseña."
fi
x11vnc -storepasswd "$VNC_PASSWORD" "$HOME/.vnc/passwd" > /dev/null 2>&1
chmod 600 "$HOME/.vnc/passwd"

# --- Cierre ordenado ---------------------------------------------------------
PIDS=()
stopping=0
cleanup() {
    stopping=1
    trap - EXIT INT TERM
    log "Cerrando el escritorio..."
    for pid in "${PIDS[@]}"; do
        kill "$pid" 2> /dev/null || true
    done
    wait 2> /dev/null || true
}
trap cleanup EXIT INT TERM

# --- Pantalla virtual --------------------------------------------------------
log "Xvfb en $DISPLAY con $SCREEN_GEOMETRY"
Xvfb "$DISPLAY" -screen 0 "$SCREEN_GEOMETRY" -ac -noreset \
    > "$HOME/.vnc/xvfb.log" 2>&1 &
XVFB_PID=$!
PIDS+=("$XVFB_PID")

for _ in $(seq 1 100); do
    [ -S "/tmp/.X11-unix/X${DISPLAY#:}" ] && break
    sleep 0.1
done
[ -S "/tmp/.X11-unix/X${DISPLAY#:}" ] || die "Xvfb no arrancó. Ver $HOME/.vnc/xvfb.log"

# --- Sesión ------------------------------------------------------------------
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && command -v dbus-launch > /dev/null 2>&1; then
    eval "$(dbus-launch --sh-syntax 2> /dev/null || true)"
fi

xdg-user-dirs-update > /dev/null 2>&1 || true
xsetroot -solid "#1b2233" 2> /dev/null || true

# --- Portapapeles ------------------------------------------------------------
# autocutsel mantiene sincronizadas las selecciones X (CLIPBOARD y PRIMARY)
# para que x11vnc pueda intercambiar el portapapeles con noVNC en los dos
# sentidos. Sin esto, copiar en la VM a veces no llega al navegador.
if command -v autocutsel > /dev/null 2>&1; then
    log "autocutsel (portapapeles)"
    autocutsel -fork > "$HOME/.vnc/autocutsel.log" 2>&1 || true
    autocutsel -selection PRIMARY -fork >> "$HOME/.vnc/autocutsel.log" 2>&1 || true
fi

log "Openbox"
openbox > "$HOME/.vnc/openbox.log" 2>&1 &
OB_PID=$!
PIDS+=("$OB_PID")

log "tint2 (panel)"
tint2 > "$HOME/.vnc/tint2.log" 2>&1 &
PIDS+=($!)

sleep 1

# Comando opcional al iniciar (ej: AUTOSTART_CMD=firefox-esr).
# No es crítico: si el programa se cierra, el escritorio sigue funcionando.
if [ -n "${AUTOSTART_CMD:-}" ]; then
    log "AUTOSTART_CMD: $AUTOSTART_CMD"
    setsid bash -lc "$AUTOSTART_CMD" > "$HOME/.vnc/autostart.log" 2>&1 &
    PIDS+=($!)
fi

# --- VNC ---------------------------------------------------------------------
log "x11vnc en el puerto $VNC_PORT"
x11vnc -display "$DISPLAY" -rfbauth "$HOME/.vnc/passwd" -rfbport "$VNC_PORT" \
    -shared -forever -noxdamage -repeat -o "$HOME/.vnc/x11vnc.log" \
    > /dev/null 2>&1 &
VNC_PID=$!
PIDS+=("$VNC_PID")

port_open() { (exec 3<> "/dev/tcp/127.0.0.1/$1") 2> /dev/null; }

for _ in $(seq 1 100); do
    port_open "$VNC_PORT" && break
    sleep 0.1
done
port_open "$VNC_PORT" || die "x11vnc no abrió el puerto $VNC_PORT. Ver $HOME/.vnc/x11vnc.log"

# --- noVNC (web) -------------------------------------------------------------
log "noVNC en el puerto $NOVNC_PORT"
websockify --web "$NOVNC_WEB" "$NOVNC_PORT" "127.0.0.1:$VNC_PORT" \
    > "$HOME/.vnc/websockify.log" 2>&1 &
WS_PID=$!
PIDS+=("$WS_PID")

for _ in $(seq 1 100); do
    port_open "$NOVNC_PORT" && break
    sleep 0.1
done
port_open "$NOVNC_PORT" || die "websockify no abrió el puerto $NOVNC_PORT. Ver $HOME/.vnc/websockify.log"

cat <<EOF

  ────────────────────────────────────────────────────────────
   Escritorio listo
   Local:  http://localhost:${NOVNC_PORT}/vnc.html?autoconnect=1&resize=scale
   Pass:   ${VNC_PASSWORD}
  ────────────────────────────────────────────────────────────

EOF

# --- Supervisión -------------------------------------------------------------
# wait -n vuelve cuando termina cualquier hijo; después confirmamos con
# kill -0 cuáles siguen vivos, para no cortar el escritorio por un proceso
# auxiliar (tint2, AUTOSTART_CMD) que se haya cerrado.
while true; do
    set +e
    wait -n
    set -e

    if [ "$stopping" = 1 ]; then
        exit 0
    fi

    for pid in "$XVFB_PID" "$OB_PID" "$VNC_PID" "$WS_PID"; do
        if ! kill -0 "$pid" 2> /dev/null; then
            warn "Se detuvo un componente crítico (pid $pid). Logs en $HOME/.vnc/"
            exit 1
        fi
    done
done
