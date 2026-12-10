# 🖥️ pc-virtual-linux

Escritorio **Debian + Openbox** que se ve desde el navegador, sin instalar nada en tu PC.
Es la versión liviana de proyectos tipo *PC-virtual*: en vez de una VM con Windows, un
contenedor Linux con Xvfb + x11vnc + noVNC.

- **Sistema:** Debian 12 (bookworm) + Openbox + tint2 + Firefox ESR + PCManFM
- **Acceso:** navegador web (noVNC), sin cliente VNC ni RDP
- **Arranque:** segundos (no es una VM, no necesita KVM)
- **RAM:** ~600 MB en uso normal
- **Modos:** GitHub Actions, Codespaces o Docker local

---

## Índice

- [Cómo funciona](#cómo-funciona)
- [Opción A: GitHub Actions (sin instalar nada)](#opción-a-github-actions-sin-instalar-nada)
- [Opción B: Docker local](#opción-b-docker-local)
- [Opción C: Codespaces](#opción-c-codespaces)
- [Contraseña y seguridad](#contraseña-y-seguridad)
- [Portapapeles](#portapapeles)
- [Atajos de teclado](#atajos-de-teclado)
- [Personalización](#personalización)
- [Estructura del repo](#estructura-del-repo)
- [Problemas comunes](#problemas-comunes)
- [Aviso](#aviso)

---

## Cómo funciona

```
navegador  ──HTTP──►  websockify/noVNC (:8006)  ──VNC──►  x11vnc (:5900)  ──►  Xvfb (:1)
                                                                                  │
                                                                     openbox + tint2
```

Todo corre como el usuario `user` (sin privilegios) dentro del contenedor.
El único requisito para entrar es la contraseña de VNC.

---

## Opción A: GitHub Actions (sin instalar nada)

No necesitás Docker en tu PC: el escritorio se arma en un runner de GitHub y te
devuelve un link público temporal.

> En un repo **público** los minutos son gratis. En uno **privado** se descuentan
> de tu cuota mensual.

### 1. Subir el proyecto a GitHub

**Con GitHub Desktop (más fácil en Windows)**

1. Instalá [GitHub Desktop](https://desktop.github.com) e iniciá sesión.
2. `File → Add local repository…` y elegí esta carpeta (`pc-virtual-linux`).
3. Si dice que no es un repositorio, aceptá **create a repository**.
4. Escribí un mensaje (`primer commit`) y pulsá **Commit to main**.
5. Pulsá **Publish repository**, elegí nombre y visibilidad, y publicá.

**Con Git en PowerShell (dentro de esta carpeta)**

```powershell
git init -b main
git add .
git commit -m "primer commit"
git remote add origin https://github.com/TU_USUARIO/pc-virtual-linux.git
git push -u origin main
```

Git para Windows abre el navegador para autenticarte; no hace falta token.

> Verificá que exista `.github\workflows\pc.yml` en el repo. Si no lo ves en el
> Explorador, activá `Ver → Mostrar → Elementos ocultos`.

### 2. Crear el secreto con la contraseña

1. En el repo: **Settings → Secrets and variables → Actions**.
2. **New repository secret**.
3. Nombre: `VNC_PASSWORD`. Valor: 8 caracteres al azar (VNC ignora el resto).

### 3. Encender

1. Pestaña **Actions → PC Virtual**.
2. **Run workflow**: elegí horas (1 a 5) y resolución, y confirmá.
3. Esperá el run. La primera vez tarda 3–5 minutos (compila la imagen); las
   siguientes ~1 minuto gracias a la caché.

### 4. Entrar

Cuando termine el paso **Abrir el túnel público**, abrí el run y mirá el
**Summary**: ahí está el link del tipo
`https://algo-random.trycloudflare.com/vnc.html?autoconnect=1&resize=scale`.

Al abrirlo, noVNC pide la contraseña: es la del secreto `VNC_PASSWORD`.

### 5. Apagar

- **Cancel workflow** en el run, o
- dejá que se apague solo al cumplirse las horas.

Cada vez que la encendés hay un **link nuevo** y el disco vuelve a cero.
Si necesitás guardar archivos, subilos a Drive/GitHub antes de apagarla.

---

## Opción B: Docker local

Requisitos: Docker Desktop (Windows/macOS) o Docker Engine (Linux).

```bash
cp .env.example .env        # editá VNC_PASSWORD
docker compose up -d --build
```

Abrí <http://localhost:8006/vnc.html?autoconnect=1&resize=scale> y poné la
contraseña del `.env`.

| Acción | Comando |
|---|---|
| Ver logs | `docker compose logs -f` |
| Reiniciar | `docker compose restart` |
| Apagar (conserva archivos) | `docker compose stop` |
| Borrar todo (incluye archivos) | `docker compose down -v` |

Los archivos dentro de `/home/user` quedan en el volumen `pc-home`.

---

## Opción C: Codespaces

El repo trae `.devcontainer/devcontainer.json` con Docker-in-Docker y el puerto
8006 reenviado.

1. En GitHub: **Code → Codespaces → Create codespace on main**.
2. Esperá a que corra `docker compose up -d --build`.
3. En la pestaña **Ports**, abrí el puerto **8006** (visibilidad *Public* si
   querés entrar desde otro dispositivo).

Codespaces tiene cuota gratuita limitada; revisá tu plan.

---

## Contraseña y seguridad

- La contraseña vive en el secreto `VNC_PASSWORD` (Actions) o en `.env` (local).
  **No la pongas en el README ni en el código.** Usá 8 caracteres variados:
  VNC ignora lo que pase de 8.
- Si `VNC_PASSWORD` está vacía, el contenedor genera una temporal y la imprime en
  los logs del arranque.
- El link de `trycloudflare.com` es público: cualquiera que lo tenga llega a la
  pantalla de noVNC. Lo único que protege el escritorio es la contraseña.
- En repos públicos, el link queda visible en el run. Usá una contraseña larga
  o hacé el repo privado.
- Dentro del contenedor, `user` tiene `sudo` sin contraseña (cómodo para instalar
  paquetes). Es un sandbox descartable: no guardes secretos reales ahí.

---

## Portapapeles

El navegador no deja que noVNC lea el portapapeles del sistema sin permiso, así
que se usa el panel lateral:

1. Copiá el texto en tu PC.
2. Abrí la barra lateral de noVNC (la flecha arriba a la izquierda) y entrá a la
   pestaña **Clipboard**.
3. Pegá el texto ahí y pulsá **Send**.
4. En la terminal de la VM pegá con `Ctrl + Shift + V` (o con el botón del medio
   del mouse).

Para copiar **desde** la VM: seleccioná el texto, abrí el panel **Clipboard**,
copialo desde ahí y pegalo en tu PC.

La imagen incluye `autocutsel`, que mantiene sincronizadas las selecciones X11
(CLIPBOARD y PRIMARY) para que el intercambio funcione en ambos sentidos.

## Atajos de teclado

| Atajo | Acción |
|---|---|
| `Win + r` | Lanzador de programas (dmenu) |
| `Win + d` | Mostrar/ocultar el escritorio |
| `Win + Enter` | Terminal (lxterminal) |
| `Win + f` | Firefox |
| `Win + e` | Archivos (PCManFM) |
| `Win + 1` / `Win + 2` | Cambiar de escritorio |
| `Ctrl + Alt + ←/→` | Cambiar de escritorio |
| `Alt + Tab` | Cambiar de ventana |
| `Alt + F4` | Cerrar ventana |
| `Win + F11` | Pantalla completa |
| Click derecho en el escritorio | Menú de aplicaciones |

En noVNC, la tecla `Win` se manda con el botón del teclado de la barra lateral
(o `Ctrl + Esc` según la versión).

---

## Personalización

### Resolución

- Actions: se elige en el formulario del workflow.
- Local: `SCREEN_GEOMETRY=1600x900x24` en `.env`.

### Zona horaria

El reloj del panel usa `TZ` (por defecto `America/Argentina/Buenos_Aires`).
Cambiala en `.env`, por ejemplo `TZ=Europe/Madrid`.

### Aplicaciones

Agregá paquetes al `Dockerfile` (línea del `apt-get install`) y reconstruí:

```dockerfile
        vim git htop neofetch \
```

### Menú y atajos de Openbox

Los archivos están en `config/openbox/`:

- `menu.xml`: entradas del click derecho.
- `rc.xml`: atajos de teclado, tema, escritorios.

Como se copian a `/home/user/.config/openbox` dentro de la imagen, para ver los
cambios hay que reconstruir (`docker compose up -d --build`). Si preferís
editarlos en caliente:

```bash
docker compose exec pc nano /home/user/.config/openbox/menu.xml
docker compose exec pc openbox --restart
```

### Abrir un programa al iniciar

En `.env` (o en el workflow, si lo agregás):

```
AUTOSTART_CMD=firefox-esr
```

### Panel (tint2)

Usa la configuración por defecto de Debian. Para tocarla:

```bash
mkdir -p ~/.config/tint2   # dentro del contenedor
tint2conf
```

---

## Estructura del repo

```
pc-virtual-linux/
├─ .devcontainer/devcontainer.json   # Codespaces
├─ .github/workflows/pc.yml          # Actions: build + túnel + link
├─ config/openbox/
│  ├─ rc.xml                         # atajos, tema, escritorios
│  └─ menu.xml                       # menú del click derecho
├─ Dockerfile                        # Debian + Xvfb + x11vnc + noVNC + Openbox
├─ docker-compose.yml                # uso local
├─ entrypoint.sh                     # arranca y supervisa la sesión
├─ .env.example                      # plantilla de variables
└─ README.md
```

---

## Problemas comunes

**El run falla en "Construir la imagen"**
Casi siempre es un paquete que cambió de nombre en Debian. Copiame el error y lo
ajusto. También puede ser falta de espacio en el runner (raro).

**El run falla en "Abrir el túnel público"**
Cloudflare a veces responde `429 Too Many Requests` a los túneles rápidos
(pasa si pedís varios seguidos). El workflow ya reintenta 3 veces y después cae
a los túneles de respaldo `localhost.run` y `serveo.net`. Si los tres fallan,
el log muestra el detalle de cada uno.

**El link no aparece en el Summary**
Mientras el run está en curso, el Summary se ve en la página del run; el URL
también queda como estado del commit (`pc-virtual`) y en el log del paso
**Abrir el túnel público** (línea `Link: ...`).

**"No se puede conectar" en noVNC**
1. ¿El paso **Arrancar el escritorio** terminó bien?
2. Probá `http://127.0.0.1:8006/vnc.html` en local para descartar el túnel.
3. Revisá `docker compose logs`.

**Contraseña incorrecta**
El protocolo VNC usa **solo los primeros 8 caracteres**: si tu contraseña es más
larga, noVNC manda los primeros 8 y x11vnc guarda los primeros 8, así que entra
igual. Si falla, revisá mayúsculas y el layout del teclado de noVNC (probá
escribirla en un campo de texto visible antes de mandarla).

**Firefox se cierra solo**
Es el sandbox de Firefox dentro del contenedor. En `docker-compose.yml` agregá:

```yaml
    security_opt:
      - seccomp:unconfined
```

o en el `Dockerfile`: `ENV MOZ_DISABLE_CONTENT_SANDBOX=1`.

**Veo "Directory listing for /" en el navegador**
Entraste a la raíz sin la ruta de noVNC. Usá `/vnc.html?autoconnect=1&resize=scale`
al final del link. Las imágenes nuevas ya traen un `index.html` que redirige
desde la raíz.

**Pantalla negra**
Suele ser x11vnc sin arrancar. Mirá `~/.vnc/x11vnc.log`:

```bash
docker compose exec pc tail -n 50 /home/user/.vnc/x11vnc.log
```

**Se ve borroso / chico**
En noVNC usá el botón de pantalla completa y `resize=scale` en la URL. También
podés subir la resolución en `.env`.

---

## Aviso

- Proyecto educativo. Usalo con moderación y solo para lo que permitan los
  [términos de GitHub](https://docs.github.com/site-policy/github-terms/github-terms-of-service):
  Actions está pensado para CI/CD, no para hospedar escritorios 24/7.
- No hay persistencia en Actions: cada run empieza limpio.
- Debian, Openbox, noVNC y Firefox son software libre con sus propias licencias.
- Este proyecto se distribuye bajo licencia MIT (ver `LICENSE`).
