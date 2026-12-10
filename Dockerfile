# syntax=docker/dockerfile:1
#
# Escritorio Debian + Openbox que se ve desde el navegador.
# Xvfb (pantalla virtual) -> x11vnc (VNC) -> noVNC/websockify (web).
#
FROM debian:bookworm-slim

LABEL org.opencontainers.image.title="pc-virtual-linux" \
      org.opencontainers.image.description="Escritorio Debian + Openbox en el navegador (Xvfb + x11vnc + noVNC)" \
      org.opencontainers.image.licenses="MIT"

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    HOME=/home/user \
    DISPLAY=:1 \
    SCREEN_GEOMETRY=1280x800x24 \
    VNC_PORT=5900 \
    NOVNC_PORT=8006

# Paquetes: todo viene de apt (nada compilado a mano), así el build es reproducible.
RUN apt-get update && apt-get install -y --no-install-recommends \
        xvfb x11vnc novnc websockify \
        openbox obconf tint2 dmenu \
        pcmanfm lxterminal \
        firefox-esr \
        dbus-x11 x11-utils x11-xserver-utils xdg-utils xdg-user-dirs \
        fonts-dejavu-core fonts-liberation \
        tzdata ca-certificates curl sudo procps \
        autocutsel \
        nano less unzip \
    && rm -rf /var/lib/apt/lists/*

# Usuario sin privilegios (sudo sin contraseña solo dentro del contenedor).
RUN useradd --create-home --shell /bin/bash --uid 1000 user \
    && echo 'user ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/user \
    && chmod 0440 /etc/sudoers.d/user \
    && mkdir -p /home/user/.vnc /home/user/.config \
    && chown -R user:user /home/user

# La raíz (/) muestra un listado de archivos; este index redirige a noVNC.
RUN printf '%s\n' \
        '<!DOCTYPE html>' \
        '<html lang="es"><head><meta charset="utf-8">' \
        '<meta http-equiv="refresh" content="0; url=vnc.html?autoconnect=1&resize=scale">' \
        '<title>Escritorio Debian + Openbox</title></head>' \
        '<body><p><a href="vnc.html?autoconnect=1&resize=scale">Entrar al escritorio</a></p></body></html>' \
        > /usr/share/novnc/index.html

# Config del escritorio. Se hornea en la imagen; el volumen de /home/user la
# conserva y podés editarla sin reconstruir (ver README).
COPY --chown=user:user config/openbox /home/user/.config/openbox

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

USER user
WORKDIR /home/user

EXPOSE 8006

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
    CMD curl -fsS http://127.0.0.1:8006/vnc.html >/dev/null || exit 1

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
