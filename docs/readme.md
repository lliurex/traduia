# TraduIA — repositorio offline en un USB (guía mínima)

## 1. Crear el repositorio en el USB

### Opción A — copiar el repositorio GVA (recomendada)

El repositorio GVA publica la última release para jammy y noble, junto con
los modelos, las dependencias Python, los paquetes del sistema y el
verificador. Se puede copiar directamente a un USB o directorio local:

    curl -fsSL http://lliurex.net/recursos/ai/traduia/copy-traduia-mirror.sh | bash

El script pide el origen (por defecto, el GVA) y el directorio de destino
(por defecto, `./traduia-mirror`). También se puede ejecutar con opciones:

    bash copy-traduia-mirror.sh --output-dir /media/usuario/USB/traduia

Omite los ficheros que ya existen con el mismo tamaño y sha256 y reintenta
cada descarga hasta tres veces.

### Opción B — generar el repositorio completo

En un equipo con el paquete `traduia` instalado y acceso a Internet:

    traduia-make-repo --full --output-dir /media/usuario/USB/traduia

Deja en el USB todos los modelos (whisper + marian + ct2), las dependencias
Python (wheels) y los paquetes del sistema de jammy y noble, con su
`manifest.json` y verificador. Requiere el paquete Python `huggingface_hub`
en el `python3` del sistema.

## 2. Instalar en otra máquina desde el USB

En el equipo destino (jammy o noble):

    sudo /media/usuario/USB/traduia/install-offline.sh

El instalador realiza únicamente el bootstrap desde el repositorio local:

- instala los dos paquetes base `zero-lliurex-traduia` y
  `zero-lliurex-piper-tts-server` con un entorno apt temporal en `/tmp`
  (no modifica `/etc/apt` ni los repositorios del sistema);
- delega el resto en `traduia-config --text install --source` apuntando
  automáticamente al directorio del repositorio, por lo que **no pregunta el
  origen**;
- no muestra menú propio ni pregunta si ejecutar la configuración.

El flujo interactivo es el mismo que el de `traduia-config`, pero en modo
texto. Las preguntas se hacen una sola vez:

- **modo**: Cliente o Servidor (obligatorio elegir);
- **Piper**: en Cliente se propone **Sí** por defecto y en Servidor **No**;
  si `piper-tts-server` ya está instalado no se pregunta y se conservan las
  voces actuales;
- **optimización** (solo Servidor): Marian por defecto u Optimized/CT2.

Opciones del instalador offline:

    sudo ./install-offline.sh --client --yes
    sudo ./install-offline.sh --server --yes
    sudo ./install-offline.sh --server --piper --optimization yes --yes

- `--client` / `--server` fijan el modo y omiten esa pregunta.
- `--piper` / `--no-piper` fijan Piper y omiten esa pregunta.
- `--optimization yes|no` fija la optimización en Servidor (en Cliente se
  ignora).
- `--yes` usa los defaults de `traduia-config` para las preguntas no
  confirmadas. Requiere indicar `--client` o `--server`, porque el modo no
  tiene default.
- Sin `--yes`, las preguntas restantes se hacen en modo texto y Enter acepta
  el default propuesto.

Si se lanza manualmente `sudo traduia-config install --text` (o se usa la
interfaz gráfica kdialog), `traduia-config` usa **GVA** como origen por
defecto y pregunta los mismos orígenes en el mismo orden: GVA, USB, LAN y
Upstream. En modo texto, la ruta USB debe existir y se acepta tanto la
carpeta del repositorio como la ruta completa de un fichero dentro de él;
se aplican las mismas comprobaciones que en el selector de kdialog. El
manifiesto solo se exige y valida en modo Servidor.

> Si `traduia-config` se ejecuta sin `--text` en un entorno sin
> `DISPLAY`/`WAYLAND_DISPLAY` o sin `kdialog`, cambia automáticamente a
> modo texto. En modo texto, `c` cancela la pregunta y Ctrl+C/Ctrl+D
> cancelan la instalación limpiando los marcadores temporales.

## 3. Despliegue masivo (varios centros y equipos)

Para desplegar TraduIA en varios centros, con varios equipos en cada uno:

- **Un servidor TraduIA por área de conectividad**: instalar **TraduIA
  servidor** (incluye los modelos).
- **Resto de equipos como clientes**: instalar **TraduIA cliente** y, si se
  necesita lectura en voz alta local, Piper. Los clientes no descargan
  modelos y usan el servidor TraduIA del área.

El repositorio GVA copiado al USB (sección 1, opción A) se puede montar en
un equipo del centro y servir por HTTP para todos los equipos del área:

    cd /media/usuario/USB/traduia
    python3 -m http.server -d . 8080

En cada equipo, al elegir el origen en `traduia-config`, seleccionar
**LAN (Advanced)** e indicar `<ip-del-equipo>:8080` (por ejemplo,
`192.168.1.10:8080`). Así el repositorio se sirve desde un único equipo del
área y los modelos solo se descargan en el servidor, sin copiar el USB ni
salir a Internet en cada equipo.

Si el equipo que sirve el repositorio es también el servidor TraduIA, usar
un puerto distinto del `8000` de TraduIA. El servidor HTTP del repositorio
solo es necesario durante el despliegue.

### Instalación por consola

En un equipo que ya disponga de `traduia-config` (paquete
`zero-lliurex-traduia`), se puede ejecutar el mismo flujo que usa
zero-center desde la consola.

Cliente:

    sudo traduia-config install --mode Client \
      --source http://192.168.1.10:8080 --piper

Servidor:

    sudo traduia-config install --mode Server \
      --source http://192.168.1.10:8080 --no-piper

- `--source` admite una URL, una ruta local o `internet`.
- `--piper` instala Piper y todas las voces; `--no-piper` lo omite.
- Si no se indica `--piper`, el default es Sí en Cliente y No en Servidor
  (si Piper ya está instalado no se pregunta y se conservan sus voces).
- `--optimization yes|no` fija la optimización (yes=CT2/optimized, no=Marian);
  en Cliente se ignora. Si se omite en Servidor se seguirá preguntando
  (Marian por defecto) salvo que se use `--yes` o exista una elección previa.
- `--yes` aplica los defaults a las preguntas no confirmadas y no pregunta
  nada; requiere `--mode`.
- `--text` usa la interfaz de texto en lugar de kdialog; también se activa
  automáticamente si no hay entorno gráfico o no existe `kdialog`.
- Añadir `--disable-meta-checks` si no hay metas de LliureX instaladas y
  se quiere configurar la tarjeta de Firefox.

La secuencia equivalente ejecutando las fases del script de zero-center por
separado sería, por ejemplo para un cliente:

    sudo traduia-config reset-source
    sudo traduia-config preinstall --mode Client \
      --source http://192.168.1.10:8080 --piper
    sudo traduia-config install-package
    sudo traduia-config postinstall

Guía completa: [`howto-export-models.md`](howto-export-models.md).
