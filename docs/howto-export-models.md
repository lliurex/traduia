# HowTo: repositorio offline de TraduIA (creación e instalación)

Este documento describe el flujo completo de trabajo con el **repositorio
offline de TraduIA**: cómo **crear** un repositorio autocontenido (modelos de
traducción y transcripción, dependencias Python y paquetes del sistema, con
un `manifest.json` de integridad) y cómo **instalar TraduIA en otras
máquinas** a partir de él, tanto por **USB** como por **red** (HTTP), o
copiando el repositorio **GVA** con `copy-traduia-mirror.sh`.

- **Máquina origen**: la que genera el repositorio. No necesita tener los
  modelos instalados: la acción `--full` los descarga de HuggingFace (con
  Internet).
- **Máquina destino**: la que instala TraduIA desde el repositorio, con
  distribución **jammy** (Ubuntu 22.04) o **noble** (Ubuntu 24.04).

Organización del documento:

- **Sección 2 — Crear el repositorio** de la forma más sencilla (un comando).
- **Sección 3 — Instalar en otra máquina** a partir del repositorio (GVA,
  USB o red), incluida la instalación completa con `traduia-config`.
- **Sección 4 — Modos avanzados**: crear u obtener el repositorio por partes
  (modelos desde una máquina que ya los tiene, fetch/wheels/debs
  independientes, publicación HTTP).
- **Sección 5 — Apéndice**: referencia de comandos con la salida literal de
  sus `--help`.

> **Requisito previo — `python3-venv`**: el equipo **destino** debe tener el
> paquete `python3-venv` **funcional y coherente con las versiones de Python
> instaladas** (jammy → Python 3.10, noble → Python 3.12). Para disponer de
> la versión correcta del paquete, el sistema operativo debe estar
> **actualizado con las últimas correcciones del repositorio de LliureX**
> mediante las herramientas de actualización de LliureX: `lliurex-upgrade`
> (gráfico) o `lliurex-up` (consola). El instalador crea el entorno
> virtual con `python3 -m venv` y la comprobación previa offline crea además
> un venv temporal de validación; si el paquete falta o no coincide con la
> versión de `python3` del sistema (por ejemplo, tras una actualización de
> Python), la creación del venv falla con un error claro y la instalación se
> aborta. En equipos sin red este paquete debe estar disponible de antemano
> (ver sección 4.5); los detalles del venv están en la sección 3.6.

---

## 2. Crear el repositorio (la forma más sencilla)

### 2.1 Una acción: `--full`

La acción `--full` genera el repositorio 100% offline en un solo paso y
**sin necesidad de tener los modelos previamente instalados** en la máquina
origen: los descarga directamente de HuggingFace.

```bash
# Repositorios por defecto: lliurex.net + Ubuntu oficial
traduia-make-repo --full --output-dir /srv/export/traduia

# Si faltan .deb locales (por ejemplo, paquetes aún no publicados):
traduia-make-repo --full --output-dir /srv/export/traduia \
  --debs-dir-jammy /ruta/a/debs-jammy --debs-dir-noble /ruta/a/debs-noble
```

> Desde la versión 0.9.9.3, `traduia-make-repo` no acepta argumentos
> posicionales: todas las acciones y opciones se indican con `--`.

- **Equivale a** ejecutar `--fetch --mode all` (whisper + marian + ct2 desde
  HuggingFace), `--wheels` (dependencias Python para jammy cp310 y noble
  cp312) y `--debs --distro all` (paquetes de `debs-jammy.txt`/`debs-noble.txt`:
  TraduIA, instaladores zero-center, Piper, voces, ONNX y dependencias
  estáticas), más el `manifest.json` global, el verificador
  `verify-models.py`, el instalador `install-offline.sh`, el script
  `copy-traduia-mirror.sh`, las listas y el índice apt local
  (`Packages`/`Packages.gz`).
- **Idempotente**: si algún paso falla se continúan los demás y al final se
  avisa (`[WARN]`) con código de salida 1; re-ejecutar el mismo comando
  reintenta solo lo que falta (los modelos ya descargados se omiten, los
  wheels y los debs se refrescan). Al terminar sin errores imprime
  `Repository ready`.
- **Requisito**: la descarga de modelos necesita el paquete Python
  `huggingface_hub` en el `python3` del sistema
  (`pip install huggingface_hub`); los pasos de wheels y debs solo usan la
  librería estándar.
- `--debs-dir-jammy <dir>` y `--debs-dir-noble <dir>` son opcionales:
  apuntan a directorios planos con `.deb` locales para cada distro. Se usan
  cuando su versión es la máxima disponible; el resto se descarga de
  lliurex.net/Ubuntu. Usa un directorio por distro para no mezclar paquetes
  de jammy y noble.
- `--extra-repo-jammy <url>` y `--extra-repo-noble <url>` añaden
  repositorios apt adicionales (repetibles) con el mismo layout que
  lliurex.net: `dists/<suite>/<component>/binary-amd64/Packages.gz`. Se
  prueban las suites `<distro>`, `<distro>-updates` y `<distro>-security`
  y los componentes `main`/`universe`. lliurex.net y Ubuntu siguen
  presentes; si el repo extra publica una versión mayor, se usa esa.
- Por defecto, las fuentes son `lliurex.net` y repositorios oficiales de
  Ubuntu (`debs-sources.conf`). `--extra-repo-jammy`/`--extra-repo-noble`
  permiten añadir repositorios extra de forma opcional.
- **Directorio de salida**: debe ser una ruta **absoluta** (se canonicaliza)
  y no puede ser un directorio de sistema. Se rechazan exactamente:
  `/`, `/usr`, `/etc`, `/var`, `/home`, `/root`, `/opt`, `/boot`, `/dev`,
  `/proc`, `/sys`, `/bin`, `/sbin`, `/lib`, `/lib32`, `/lib64`, `/run`,
  `/tmp`, `/srv`, `/media`, `/mnt`; y **cualquier ruta dentro de los árboles
  protegidos** `/usr`, `/etc`, `/boot`, `/var`, `/run`, `/root`, `/home`,
  `/proc`, `/sys`, `/dev`, `/bin`, `/sbin`, `/lib*` (por ejemplo `/usr/bin`
  o `/etc/traduia`). Los destinos de datos sí se aceptan:
  `/srv/export/traduia`, `/media/<usuario>/<usb>`, `/opt/<app>`, `/mnt/disco/…`.
  Los borrados internos (`.cache`, debs) quedan confinados a ese directorio.
- **Limpieza y permisos automáticos**: al terminar, el repositorio se
  prepara para su distribución: se eliminan los artefactos internos de
  HuggingFace (metadatos `.cache/` y ficheros `.gitattributes`) y se
  garantizan permisos de lectura universal (`a+rX`), de modo que el
  contenido se pueda copiar a un USB con un usuario normal aunque el
  comando se haya ejecutado con `sudo` (el `verify-models.py` conserva su
  bit de ejecución).

### 2.2 Qué contiene el repositorio

El repositorio tiene un **único `manifest.json` en la raíz** que cubre todo
el contenido (`whisper-small/` + los sets presentes + wheels + debs), con
`size` + `sha256` por fichero. Estructura resultante:

```
/srv/export/traduia/
├── manifest.json          # manifest GLOBAL (todo el contenido)
├── verify-models.py       # verificador de integridad (sección 2.3)
├── install-offline.sh     # instalador de paquetes offline
├── copy-traduia-mirror.sh # copia del repositorio GVA
├── whisper-small/…        # UNA sola copia, compartida
├── ct2/opus-mt-{par}/…    # set optimizado (CTranslate2)
├── marian/opus-mt-{par}/… # set original (Marian)
├── wheels/…               # dependencias Python (offline total)
├── debs/jammy/…           # paquetes de debs-jammy.txt + Packages
└── debs/noble/…           # paquetes de debs-noble.txt + Packages
```

Ejemplo de `manifest.json`:

```json
{
  "version": 1,
  "generated": "2026-08-06T12:00:00Z",
  "mode": "marian",
  "files": [
    {"path": "whisper-small/model.bin", "size": 484114091, "sha256": "abc123…"}
  ]
}
```

> Todas las acciones de `traduia-make-repo` son **aditivas**: se puede
> ejecutar una vez por cada cosa que se quiera llevar, apuntando siempre al
> **mismo** directorio de salida; `whisper-small` solo se copia en la primera
> ejecución — **nunca se duplica** — y re-ejecutar refresca los ficheros
> (idempotente, útil al actualizar). El `mode` del manifest se detecta del
> contenido (`ct2` | `marian` | `both`) y el verificador `verify-models.py`
> se escribe/actualiza en cada ejecución. Las especializaciones (un solo
> set, wheels o debs por separado, modelos desde un directorio local…) se
> detallan en la sección 4.

### 2.3 Verificación de la integridad

`traduia-make-repo` genera junto al manifest un verificador
(`verify-models.py`). Se comprueba que cada fichero coincide con su sha256:

```bash
cd /srv/export/traduia
python3 verify-models.py                    # todo el repositorio
python3 verify-models.py --mode ct2 <dir>   # solo whisper + un set
```

- Imprime `OK: <ruta>` por fichero (o `FALTA/TAMAÑO:` / `SHA256 INCORRECTO:` /
  `ERROR NO LEGIBLE:`), un resumen final y devuelve `exit 0` si todo es
  correcto o `1` si hay errores. Con `--mode` falla si el set pedido no está
  en el manifest.
- El verificador trata el manifest como **entrada no confiable** (mismas
  reglas que el instalador: rutas normalizadas, sin `..`, sin absolutas, con
  límites de tamaño y sin duplicados). Las rutas que no están bajo
  `whisper-small/`, `ct2/`, `marian/`, `wheels/`, `debs/` ni son
  `verify-models.py`, `install-offline.sh`, `copy-traduia-mirror.sh`,
  `debs-jammy.txt`, `debs-noble.txt` o `debs-sources.conf` se avisan con
  `[WARN]` y se ignoran.
- **Symlinks**: los de **directorio** hacia discos de datos se siguen y
  verifican con normalidad (`ct2 -> /mnt/disco/ct2`); los de **fichero** y
  los que apuntan a árboles de sistema (`/etc`, `/usr`, …) se reportan como
  ruta no segura. La política se controla con `TRADUIA_SYMLINK_POLICY`
  (ver el cuadro de la sección 3.3): `strict` rechaza cualquier symlink que
  salga del repositorio y cualquier otro valor se aplica como
  `allow-dirs`, el valor por defecto.
- El verificador viaja con el repositorio (USB o repo HTTP), así que puede
  ejecutarse en cualquier máquina sin copiar nada de esta documentación.

---

## 3. Instalar en otra máquina desde el repositorio

### 3.1 Poner el repositorio a disposición

El repositorio se puede obtener de tres formas: el repositorio **GVA** ya
publicado, un repositorio generado en la sección 2 (o con los modos
avanzados de la sección 4) copiado a **USB**, o ese mismo repositorio
publicado por **red (HTTP)**. Todas usan el mismo contenido; solo cambia
cómo llega a la máquina destino.

**Desde GVA** — el repositorio publicado en
`http://lliurex.net/recursos/ai/traduia` se mantiene actualizado con la
última release (jammy y noble) e incluye los modelos, las dependencias
Python, los paquetes del sistema, el `manifest.json`, el verificador y
`copy-traduia-mirror.sh`. Para replicarlo en un USB o directorio local:

```bash
curl -fsSL http://lliurex.net/recursos/ai/traduia/copy-traduia-mirror.sh | bash

# o, con el script ya descargado:
bash copy-traduia-mirror.sh --output-dir /media/usuario/USB/traduia
```

El origen por defecto es el GVA y el destino `./traduia-mirror`; se pueden
indicar otros con `--source` y `--output-dir`. El script omite los ficheros
que ya existen con el mismo tamaño y sha256, verifica cada descarga y
reintenta hasta tres veces. El destino debe ser escribible y no puede estar
dentro de directorios del sistema.

**Por USB** — el contenido se copia al USB (o se genera directamente sobre
él; la autodetección de filesystems hará la copia):

```bash
rsync -a --progress /srv/export/traduia/ /media/usuario/USB/traduia/
sync

# Verificación de la copia (el verificador viaja con el repositorio):
python3 /media/usuario/USB/traduia/verify-models.py
```

Para una validación rápida del repositorio también se puede usar
`traduia-config validate /media/usuario/USB/traduia` (ver sección 3.3).

> **Nota**: `traduia-config validate` **no** equivale al verificador de
> ficheros: solo comprueba que el `manifest.json` es un repositorio válido
> (existe, con `files[]` no vacío y al menos un set `ct2/` o `marian/`). No
> comprueba la presencia de los ficheros ni su tamaño/sha256; para la
> verificación de integridad por fichero se usa `verify-models.py` (o
> `traduia-verify-models` en el sistema).

Estructura en el USB:

```
USB/traduia/
├── manifest.json
├── verify-models.py
├── install-offline.sh
├── copy-traduia-mirror.sh
├── whisper-small/…
├── ct2/opus-mt-{par}/…    # (si se llevó el set ct2)
├── marian/opus-mt-{par}/… # (si se llevó el set marian)
├── wheels/…               # (opcional: dependencias Python, offline total)
├── debs/jammy/…           # (opcional: paquetes de jammy)
└── debs/noble/…           # (opcional: paquetes de noble)
```

Espacio aproximado (tamaños reales): el modo **ct2 ≈ 1.3 GB** (whisper
~0.45 GB + 10 pares ~0.8 GB) y el modo **marian ≈ 3.7 GB**.
Whisper-small está compartido, no se suma dos veces. Si el USB lleva
**ambos modos** (aditivo), la instalación usará solo uno. Es recomendable
usar un USB con espacio suficiente.

> **Nota**: el USB **no** incluye los marcadores de modo (`.use_ct2` /
> `.use_marian`). Los crea el instalador en la máquina destino según el set
> copiado; el servidor, además, los autodetecta desde el disco si no existen.

**Dependencias Python en el USB (offline total)**: los wheels generados
quedan en `wheels/` dentro del mismo repositorio y el instalador los usa
automáticamente (no hay ningún paso adicional en el cliente): los valida
antes de instalar (sección 3.6) y después instala con `--no-index`. Sin
wheels, la instalación avisa con `[WARN]` y las dependencias Python se toman
de internet (comportamiento histórico).

**Por red (HTTP)** — se publica el repositorio en un servidor de ficheros
estáticos. Requisitos: la máquina **origen** del repositorio y un
**servidor** que pueda servir ficheros estáticos por HTTP (nginx, Apache,
lighttpd, o un contenedor/servidor de ficheros cualquiera).

```bash
rsync -a /srv/export/traduia/ server:/var/www/public/models/traduia/
```

(o `scp -r` si se prefiere, aunque `rsync` permite reanudar copias grandes).

> Si el repositorio se generó con wheels, los clientes instalan también las
> **dependencias Python** desde este mismo repo HTTP (`--no-index`
> automático + `pip check`): despliegues de aula sin salida a internet. El
> instalador los **valida antes de instalar** (sección 3.6); si el repo
> declara wheels pero no se pueden descargar ni verificar, la instalación
> **aborta** con error. Sin wheels, las dependencias van a PyPI (aviso
> `[WARN]`).

> Si el repositorio lleva también `debs/<distro>/` (sección 4.5), los
> clientes pueden obtener los paquetes `traduia` y `zero-lliurex-traduia`
> desde el propio repo HTTP (útil en equipos sin acceso a los repositorios
> de LliureX): se descargan los `*.deb` y se instalan con `apt install ./…`
> (o `dpkg -i` + `apt -f install`), en el orden de la sección 3.2.

Configuración del servidor web (ejemplo con nginx):

```nginx
location /public/models/traduia/ {
    alias /var/www/public/models/traduia/;
    autoindex off;
    expires 30d;            # ficheros inmutables: cacheables
}
```

Con Apache:

```apache
Alias /public/models/traduia/ /var/www/public/models/traduia/
<Directory /var/www/public/models/traduia/>
    Options Indexes
    Require all granted
</Directory>
```

> **Proxy caching**: todo el tráfico del cliente son GET a ficheros estáticos
> (manifest.json + modelos), perfectamente cacheable. Si los modelos cambian,
> se regenera el manifest y se vuelve a sincronizar; la verificación sha256
> del cliente garantiza consistencia incluso con una caché intermedia.

> **Sin repositorio en la red de la organización**: para una prueba rápida
> o un aula puntual, el propio directorio del repositorio puede servirse
> temporalmente con el servidor web integrado de Python, ejecutando en la
> raíz del repositorio `python3 -m http.server -p PUERTO`; no es una
> solución para producción, pero permite apuntar a los clientes a
> `http://<máquina>:PUERTO/` sin configurar un servidor web.

Verificación de la publicación:

```bash
# El manifest debe responder:
curl -fsSL http://servidor:puerto/public/models/traduia/manifest.json

# Prueba de instalación completa en un equipo cliente:
install-models-traduia --url http://servidor:puerto/public/models/traduia
```

### 3.2 Preparación del equipo destino: paquetes del sistema

**Instalación previa de los paquetes del sistema (solo USB / offline total)**:

La forma recomendada es usar el instalador incluido en el repositorio:

```bash
# En el USB/directorio del repositorio:
sudo ./install-offline.sh
```

El instalador:

- Detecta la distro (`jammy`/`noble`) y el directorio desde el que se ejecuta.
- Usa un entorno apt temporal en `/tmp`: copia las fuentes y preferencias del
  sistema, añade `debs/<distro>/` y aplica pins a 500 a los paquetes
  distribuidos. Apt elige la versión mayor entre todas las fuentes.
- **No modifica** `/etc/apt`, `/var/lib/apt/lists` ni `/var/cache/apt`.
- Instala únicamente los paquetes base `zero-lliurex-traduia` y
  `zero-lliurex-piper-tts-server`.
- Al terminar elimina el entorno temporal y ejecuta
  `traduia-config --text install --source <directorio>`; no pregunta el
  origen porque usa siempre el directorio del repositorio.

Opciones:

```bash
sudo ./install-offline.sh
sudo ./install-offline.sh --client --yes
sudo ./install-offline.sh --server --yes
sudo ./install-offline.sh --server --piper --optimization yes --yes
sudo ./install-offline.sh --client --no-piper
```

- `--client` / `--server` fijan el modo.
- `--piper` / `--no-piper` fijan Piper y omiten esa pregunta.
- `--optimization yes|no` fija la optimización (yes=CT2/optimized,
  no=Marian); en Cliente se ignora.
- `--yes` aplica los defaults de las preguntas no confirmadas y no pregunta
  nada. Requiere `--client` o `--server` porque el modo no tiene default.
- Sin `--yes`, las preguntas restantes se hacen en modo texto y Enter acepta
  el default propuesto.
- El default de Piper es Sí en Cliente y No en Servidor; si
  `piper-tts-server` ya está instalado no se pregunta y se conservan las voces
  actuales.

No existe menú propio del instalador ni pregunta final: todo el flujo de
preguntas e instalación queda delegado en `traduia-config`. La instalación
offline se registra como configurada en zero-center a través de
`traduia-config`. Piper usa `Service=False`, por lo que no necesita
`set-configured`.

También se puede ejecutar la configuración de forma explícita:

```bash
sudo traduia-config --text install --mode Server --source /media/usuario/USB/traduia
sudo traduia-config --text install --mode Client --source /media/usuario/USB/traduia
# añadir --piper/--no-piper, --optimization yes|no y --yes si se quiere fijar
```

Si se prefiere hacerlo a mano, el repositorio también es una fuente apt
plana:

```bash
CODENAME=$(. /etc/os-release; echo "$VERSION_CODENAME")
echo "deb [trusted=yes] file:/media/usuario/USB/traduia/debs/$CODENAME ./" \
    | sudo tee /etc/apt/sources.list.d/traduia-offline.list
sudo apt-get update
sudo apt-get install zero-lliurex-traduia traduia piper-tts-server
sudo rm /etc/apt/sources.list.d/traduia-offline.list
```

> **Versiones**: el repositorio offline y las fuentes del sistema se
> combinan con pins a 500 para los paquetes distribuidos; apt instala la
> versión mayor disponible. En `traduia-config install`/`install-package`,
> `zero-lliurex-traduia` se autoactualiza cuando el origen no es Upstream
> (incluye GVA, USB y LAN). `traduia` se instala con
> `apt-get install --reinstall --allow-downgrades` desde el entorno
> preparado, para que se aplique la versión elegida por apt aunque ya
> estuviera instalado.

### 3.3 Instalación completa con `traduia-config` (recomendada)

Para una instalación completa de forma sencilla desde la terminal, se puede
usar la herramienta `traduia-config` (`/usr/sbin/traduia-config`), que
realiza la instalación de forma semejante a como se haría desde zero-center:

```bash
sudo traduia-config install
```

El comando `install` reproduce el flujo de zero-center:

1. **Q&A interactivo** (diálogos kdialog, o texto con `--text` o si no
   hay entorno gráfico/kdialog): modo de instalación (Cliente o Servidor,
   obligatorio elegir), origen de paquetes y modelos (**GVA** por defecto,
   **USB (Advanced)**, **LAN (Advanced)** o **Upstream repositories
   (Advanced)**), Piper y optimización (Marian por defecto u Optimized/CT2,
   experimental). El default de Piper es Sí en Cliente y No en Servidor; si
   Piper ya está instalado no se pregunta y se conservan sus voces. La
   optimización se pregunta en modo Servidor siempre que no exista el
   marcador, aunque el repositorio solo traiga un set; hay que elegir el set
   disponible.

   Opciones que permiten omitir preguntas:

   - `--mode Client|Server`, `--source <internet|path|url>`,
     `--piper`/`--no-piper`, `--optimization yes|no`;
   - `--yes` aplica los defaults a las preguntas no confirmadas; requiere
     `--mode` porque el modo no tiene default;
   - `--text` fuerza la interfaz de texto. En modo texto las opciones se
     numeran, `c` cancela la pregunta y Ctrl+C/Ctrl+D cancelan la instalación
     ejecutando la misma limpieza que el botón cancelar de kdialog.
2. **Instalación del paquete** `traduia`: `preInstall` prepara el entorno apt
   temporal con las fuentes del sistema, el repositorio elegido y pins a 500
   para los paquetes distribuidos; apt elige la versión mayor. En la ruta de
   terminal, `traduia-config install`/`install-package` autoactualiza
   `zero-lliurex-traduia` cuando el origen no es Upstream (incluye GVA, USB
   y LAN) y después instala `traduia` con `apt-get install --reinstall
   --allow-downgrades`. En el flujo de zero-center, el apt del paquete lo
   realiza el propio zero-center entre `preInstall` y `postInstall`;
   `postInstall` ya no reinstala `traduia`.
3. **Descarga de modelos** desde el origen elegido: con GVA/USB/LAN se usa
   `install-models-traduia --from <dir|url>`; con Upstream, sin `--from`. Si
   el repositorio lleva wheels (sección 4.4), las dependencias Python se
   instalan offline (sección 3.6). Esta descarga solo se realiza en modo
   Servidor.
4. **Entradas web**: la tarjeta de `lliurex-firefox-settings` se configura
   en ambos modos (Cliente y Servidor) si hay metas instaladas
   (`lliurex-meta-adi` / `lliurex-meta-lab-pro`) o si la comprobación de
   metas se omite (ver la opción `--disable-meta-checks` más abajo). La
   entrada Ainur (`lliurex-www`) solo se crea en modo Servidor y con el
   paquete `lliurex-www` instalado; en un cliente nunca se crea.

Cuando el origen no es Upstream, se valida como repositorio. En modo
**Servidor** debe contener un `manifest.json` con `files[]` y al menos un
set (`ct2/` o `marian/`). En modo **Cliente** basta con el índice
`debs/<codename>/Packages`, porque no se descargan modelos: solo se instala
el paquete y se configura la entrada de Firefox cuando procede. En el
selector USB de kdialog, o en modo texto, se acepta tanto la carpeta del
repositorio como la ruta completa de un fichero dentro de él; la ruta debe
existir y se resuelve la raíz del repositorio antes de validar.

> **Manifest no confiable**: el `manifest.json` de GVA/USB/LAN se trata como
> entrada no confiable. Se exige que `files[]` sea una lista acotada de
> objetos con `path` **relativo y normalizado**: las rutas absolutas, con
> `..`, con `./`, con `//`, con barra final, con `\\`, con NUL o de más de
> 4096 caracteres abortan la instalación, igual que los `size` que no sean
> enteros ≥ 0, los `sha256` que no sean 64 hex, las rutas duplicadas y los
> `manifest.json` de más de 64 MiB o con más de 100 000 entradas.
>
> **Rutas desconocidas**: las que no están bajo `whisper-small/`, `ct2/`,
> `marian/`, `wheels/`, `debs/` ni son `verify-models.py`,
> `install-offline.sh`, `copy-traduia-mirror.sh`, `debs-jammy.txt`,
> `debs-noble.txt` o `debs-sources.conf` (por ejemplo un `README.md` o un
> `.DS_Store` de un USB usado en macOS) **no abortan**: se avisa con
> `[WARN]` y se ignoran (no se instalan).
>
> **Symlinks**: se permiten los symlinks de **directorio** que apuntan a
> discos de datos (`/opt/ai/traduia/models/ct2 -> /mnt/disco/ct2`,
> `/srv`, `/media`, `/tmp`), de modo que se puede mover el almacén de
> modelos a otro disco sin cambiar la configuración. Se rechazan siempre:
> los symlinks que apunten a árboles de sistema (`/etc`, `/usr`, `/var`,
> `/root`, `/home`, …) y los symlinks de **fichero**. Los **borrados** siguen
> siendo estrictos y no son configurables: nunca atraviesan un symlink que
> escape del directorio base; si el árbol de salida contiene uno, la limpieza
> se omite con un aviso en lugar de abortar.
>
> **Política de symlinks** — variable de entorno `TRADUIA_SYMLINK_POLICY`,
> que afecta a `install-models-traduia`, `traduia-verify-models` y al
> `verify-models.py` generado:
>
> | Valor | Comportamiento |
> |---|---|
> | `allow-dirs` (por defecto) | Se permiten los symlinks de **directorio** que salen del repositorio, con destino fuera de los árboles de sistema. Se rechazan los de fichero y los dirigidos a `/`, `/etc`, `/usr`, `/boot`, `/var`, `/run`, `/root`, `/home`, `/proc`, `/sys`, `/dev`, `/bin`, `/sbin`, `/lib*`. |
> | `strict` | Se rechaza **cualquier** symlink que salga del repositorio (comportamiento anterior al endurecimiento). |
>
> **Cualquier otro valor** (un `STRICT` en mayúsculas, `allow`, `strict=1`,
> una cadena vacía…) **no es un error**: se aplica silenciosamente como
> `allow-dirs`. Por eso conviene escribir el valor en minúsculas y exacto:
>
> ```bash
> export TRADUIA_SYMLINK_POLICY=strict   # rechazo total de symlinks salientes
> sudo -E install-models-traduia --dir /media/usuario/USB/traduia install
> python3 verify-models.py              # hereda la misma variable
> ```
>
> La variable no se lee de `/etc/traduia/models-repo.conf`: se toma del
> entorno del proceso, así que hay que exportarla en cada invocación
> (`sudo -E` si se ejecuta con `sudo`).

La comprobación de metas se puede omitir con la opción `--disable-meta-checks`
(equivale a `TRADUIA_SKIP_METAS_CHECK=1`): la tarjeta de Firefox se configura
aunque no haya metas instaladas. La limitación de Ainur al modo Servidor se
mantiene en todos los casos:

```bash
sudo traduia-config install --disable-meta-checks
# la opción también se acepta antes del comando:
sudo traduia-config --disable-meta-checks install
```

La opción se puede combinar con `preinstall` y `postinstall` (por ejemplo,
para reproducir el flujo de zero-center desde la terminal). En el flujo de
zero-center el equivalente es la variable `TRADUIA_SKIP_METAS_CHECK=1` en el
entorno del proceso `postinstall`.

> **Permisos**: `help`, `status` y `validate <directorio>` funcionan sin root
> (solo lectura y sin descargas). El resto (`install`, `install-package`,
> `configure`, `remove`, `preinstall`, `postinstall`, `reset-source` y
> `validate <url>`) requiere root: la ejecución se realiza con `sudo`,
> `pkexec` o desde una terminal de root; en otro caso se muestra el aviso
> `This command must be run as root` y se termina. Otros subcomandos:
> `install-package` (instala `traduia` con el entorno apt preparado),
> `configure` (escribe modo/origen/Piper y ejecuta `postinstall`),
> `reset-source` (elimina el origen guardado), `remove` (pregunta si se
> eliminan los modelos y limpia paquete y entradas), `status` (estado de las
> entradas web), `validate <dir|url>` (validación rápida de la estructura
> del manifest; no verifica los ficheros, ver sección 3.1) y
> `preinstall`/`postinstall` (flujo interno que usa zero-center). Al
> completar la instalación, el paquete se registra como configurado en
> zero-center (`set-configured`); al eliminarse, se registra como no
> configurado (`set-non-configured`). El retorno de estas notificaciones no
> es crítico para la operación.

> **Offline total (USB)**: `install-offline.sh` instala primero los paquetes
> base `zero-lliurex-traduia` y `zero-lliurex-piper-tts-server` desde
> `debs/<distro>/` y delega en `traduia-config --text install --source`, que
> instala después `traduia` y los modelos desde el mismo repositorio (ver
> sección 3.2). Con origen **GVA** o **LAN** se asume red: `traduia` se
> instala con apt de forma normal y este paso no es necesario.

### 3.4 Instalación por pasos y clientes del repositorio HTTP

Como alternativa a `traduia-config install`, los modelos se pueden
instalar directamente con `install-models-traduia`, indicando el origen
del repositorio:

**Opción rápida (recomendada)** — sin cp/rsync manual, el instalador copia
desde el directorio:

```bash
sudo install-models-traduia --dir /media/usuario/USB/traduia
sudo install-models-traduia optimized --dir /media/usuario/USB/traduia

# o con autodetección url/ruta local:
sudo install-models-traduia --from /media/usuario/USB/traduia
```

**Opción manual** — copia previa a la instalación:

```bash
sudo mkdir -p /opt/ai/traduia/models
sudo rsync -a --progress /media/usuario/USB/traduia/whisper-small/ /opt/ai/traduia/models/whisper-small/
sudo rsync -a --progress /media/usuario/USB/traduia/ct2/ /opt/ai/traduia/models/ct2/
# (o marian:  sudo rsync -a --progress /media/usuario/USB/traduia/marian/ /opt/ai/traduia/models/marian/)
```

> **Importante**: la estructura destino debe ser la estándar:
> `/opt/ai/traduia/models/whisper-small/` + `ct2/` o `marian/`. Si se copian
> ambos sets, el instalador detecta `complete:both` y el modo lo deciden el
> flag `optimized`/los marcadores.

**Configuración de los clientes para un repositorio HTTP**: la URL base del
repositorio (la raíz que contiene `manifest.json`) se fija con cualquiera de
estos mecanismos (**prioridad de mayor a menor**):

1. **Parámetro CLI**:
   ```bash
   install-models-traduia --url http://servidor:puerto/public/models/traduia
   install-models-traduia optimized --url http://servidor:puerto/public/models/traduia
   # o con autodetección:
   install-models-traduia --from http://servidor:puerto/public/models/traduia
   ```
2. **Variable de entorno**:
   ```bash
   export TRADUIA_MODELS_URL=http://servidor:puerto/public/models/traduia
   install-models-traduia install
   ```
3. **Fichero de configuración** (recomendado para despliegues), `/etc/traduia/models-repo.conf`:
   ```bash
   TRADUIA_MODELS_URL=http://servidor:puerto/public/models/traduia
   ```
   (puede sembrarse con puppet/ansible o por otro paquete).
4. **Sin ninguna configuración** → HuggingFace.

El repositorio GVA es un repositorio HTTP más: se puede usar directamente
con `--url http://lliurex.net/recursos/ai/traduia` o con `--from`.

El instalador descarga del manifest global solo `whisper-small/` + el set de
su modo (`ct2` si `optimized`, si no `marian`), con verificación de tamaño y
sha256 por fichero y validación de completitud **antes** de descargar.

### 3.5 Verificación de los ficheros instalados

Tras instalar (desde USB o HTTP), el instalador **verifica automáticamente**
el set instalado contra el manifest del origen (tamaño + sha256 por fichero)
y aborta si algo falla. Además guarda un **manifest persistente** en
`/opt/ai/traduia/models/manifest.json` (whisper + los sets completos en el
sistema) para poder re-verificar cuando se quiera:

```bash
# Verificación posterior (herramienta del sistema, con i18n):
traduia-verify-models                        # por defecto /opt/ai/traduia/models
traduia-verify-models --mode ct2             # solo whisper + set ct2
traduia-verify-models /ruta/a/modelos

# O con el verificador del repositorio/USB:
python3 /media/usuario/USB/traduia/verify-models.py /opt/ai/traduia/models
python3 /media/usuario/USB/traduia/verify-models.py --mode marian /opt/ai/traduia/models
```

> En la **copia manual rsync** (sin `--dir`), se puede usar el verificador
> del USB con `--mode` para comprobar el set copiado: si el USB lleva ambos
> sets y solo se instaló uno, `--mode` verifica solo el instalado.

A continuación se instala el paquete `traduia` (deb o zero-center) de forma
normal. El instalador:

- Comprueba `/opt/ai/traduia/models` **antes** de descargar.
- La descarga es **por-set**: si el set pedido ya está **completo** en disco
  (copiado desde USB o de una instalación anterior) → **skip**; si no, se
  **descarga/completa** lo que falte (desde el repo HTTP si está configurado,
  o desde HuggingFace).
- En `traduia-config` (terminal o zero-center), en modo **Servidor** se
  pregunta la optimización (`Marian` por defecto u `Optimized`/CT2
  experimental) si no existe el marcador; se puede fijar con
  `--optimization yes|no` o aplicar el default con `--yes`. Con esa respuesta
  se ejecuta `install-models-traduia [install|optimized]`.

### 3.6 Instalación de las dependencias Python (con/sin wheels)

La descarga local **se aplica a los modelos**; las dependencias Python del
venv dependen de si el repositorio lleva wheels (sección 4.4):

- **Con wheels**: instalación **100% offline** — antes de tocar el entorno
  definitivo, el instalador realiza una **comprobación previa** en dos
  partes:
  1. **Coherencia repo↔manifest**: si el origen es un directorio (`--dir`),
     comprueba que cada wheel listado en el `manifest.json` existe en
     `wheels/` con su tamaño y sha256, y que no hay wheels presentes que el
     manifest no liste; cualquier inconsistencia aborta la instalación.
  2. **Completitud del repositorio de wheels (paquetes Python)**: en un
     **venv temporal** ejecuta
     `pip install --dry-run --no-index --find-links` con el árbol completo
     de dependencias (incluido torch y `ctranslate2`);
     si la resolución falla, el repositorio de wheels está incompleto y la
     instalación aborta con error, sin haber modificado nada.
  Superada esa comprobación, se instala con
  `pip install --no-index --find-links` contra `wheels/`.
- **Sin wheels**: el instalador **descarga las dependencias de internet**
  (PyPI + índice CPU de torch), avisando con `[WARN]` antes de empezar. Solo
  se llega aquí si el repositorio no declara wheels; si los declara y no se
  pueden descargar ni verificar (caso HTTP), la instalación aborta.

Comportamiento común de la instalación de dependencias:

- Todos los fallos de `pip` son **fatales** y quedan registrados en
  `/var/log/traduia-install.log`; ante un error se muestran las últimas 60
  líneas del registro junto al mensaje.
- La consistencia del entorno se verifica siempre con `pip check` al final
  de la instalación de dependencias (con o sin wheels).
- El venv (`/opt/ai/traduia/venv`) se **recrea limpio** en cada instalación
  (`python3 -m venv --clear`) y se prepara **antes** de la descarga de los
  modelos (torch incluido); requiere el requisito previo de `python3-venv`
  descrito al inicio del documento. Con wheels simplemente no necesita salir
  a la red.

### 3.7 Verificación tras la instalación

```bash
# Marcadores de modo (los crea el instalador):
#   set ct2    -> existe .use_ct2, no existe .use_marian
#   set marian -> existe .use_marian, no existe .use_ct2
ls -la /opt/ai/traduia/models/.use_ct2 /opt/ai/traduia/models/.use_marian

# El servidor debe arrancar y abrir el navegador sin descargar nada:
/usr/bin/traduia

# Se comprueba que no hay tráfico de modelos a huggingface.co:
# (sin configuración TRADUIA_MODELS_URL y con modelos completos, no debe
#  haber conexiones salientes al instalar)
```

También es posible comprobar el estado de las entradas web con
`traduia-config status` (ver sección 3.3).

### 3.8 Cómo decide el servidor el modo de modelos (ct2/marian)

Al arrancar, `traduia_server.py` muestra en consola qué modo usa y por qué:

- **Un solo marcador presente** → es un *override* explícito: `.use_ct2` →
  CT2, `.use_marian` → Marian. Se valida contra el disco; si el set marcado
  no está completo, avisa y **cae al otro set disponible** (fallback).
- **Ambos marcadores presentes** → **prioridad Marian** (con fallback a CT2
  si Marian no está completo).
- **Sin marcadores** → **detección desde disco**; si ambos sets están
  completos, **prioridad Marian**.
- **Sin ningún set completo** → error claro al arrancar indicando la
  ejecución de `install-models-traduia install`.

> **Nota**: el instalador **nunca deja ambos marcadores** (son excluyentes).
> La situación "ambos presentes" solo puede darse si se crean manualmente
> (p.ej. `touch /opt/ai/traduia/models/.use_marian` junto a un `.use_ct2`
> existente) — en ese caso actúa el desempate: prioridad Marian, con fallback
> a CT2 si Marian no está completo en disco.

Cualquier problema al cargar un modelo (Whisper, Marian o CT2) se muestra
como `[WARN]` en la consola. El servidor carga siempre los modelos desde
disco con `local_files_only`/offline, por lo que en ejecución nunca se
descarga nada.

---

## 4. Modos avanzados: crear el repositorio por partes

La sección 2 muestra la forma más sencilla (`--full`). Esta sección detalla
cada parte por separado, para los casos en que se quiera controlar cada paso
o partir de material ya existente (p. ej. una máquina con los modelos ya
instalados).

### 4.1 Preparar los modelos en la máquina origen

En una máquina con Internet, los modelos se descargan una sola vez:

```bash
# Modelos originales (Marian, sin cuantizar):
install-models-traduia install

# Modelos optimizados (CTranslate2, más rápidos; experimentales):
install-models-traduia optimized

# Ambos sets en la misma ejecución (Marian primero; prioridad Marian):
install-models-traduia all
```

> Con `all` quedan instalados los dos sets y el marcador efectivo es
> `.use_marian` (prioridad Marian); para usar el modo optimizado hay que
> renombrar a mano el marcador `.use_marian` por `.use_ct2` en
> `/opt/ai/traduia/models` (el instalador lo avisa al terminar). Con
> `all optimized` el marcador queda en `.use_ct2` sin aviso.

> Sin parámetros, `install-models-traduia` muestra la ayuda (y `--help`).
> Se usa `install` (o `install optimized`) para instalar explícitamente.

Los modelos quedan en `/opt/ai/traduia/models` con esta estructura:

```
/opt/ai/traduia/models/
├── .use_ct2 (o .use_marian)   # marcador del modo efectivo — SOLO uno, excluyente
├── whisper-small/              # STT (faster-whisper, formato ct2)
├── ct2/                        # solo si se instaló optimized
│   └── opus-mt-{par}/
└── marian/                     # solo si se instaló sin optimized
    └── opus-mt-{par}/
```

> **Marcadores**: el instalador crea **uno solo** (`.use_ct2` o
> `.use_marian`), el del último modo ejecutado; son excluyentes. Si se
> ejecutan ambos comandos en secuencia, queda el del último.

> Los marcadores **no se publican** en el repositorio: `traduia-make-repo`
> solo copia `whisper-small/` y los sets pedidos más el `manifest.json`. El
> instalador crea el marcador adecuado en cada cliente y el servidor lo
> autodetecta desde el disco si no existe.

### 4.2 Generar el repositorio desde modelos locales

Con los modelos ya presentes en `/opt/ai/traduia/models` (sección 4.1), el
repositorio se genera con `traduia-make-repo` indicando el directorio de
origen:

```bash
# Modo original (Marian):
traduia-make-repo --export --models-dir /opt/ai/traduia/models --mode marian --output-dir /srv/export/traduia

# Modo optimizado (CTranslate2):
traduia-make-repo --export --models-dir /opt/ai/traduia/models --mode ct2 --output-dir /srv/export/traduia

# Ambos sets en una sola ejecución:
traduia-make-repo --export --models-dir /opt/ai/traduia/models --mode all --output-dir /srv/export/traduia
```

- **Validación**: el script comprueba que el/los set(s) pedidos estén
  completos (whisper-small + los 10 pares; con `all`, ambos sets) y se niega
  a generar un repositorio incompleto, listando lo que falta. Para el set
  ct2 acepta ambos layouts de vocabulario: `vocabulary.txt` (conversión
  local) o `vocab.json` (repos pre-convertidos como
  `mijuanlo/opus-mt-*-ct2-int8`).
- **Exclusiones**: los artefactos de HuggingFace (`whisper-small/.cache/…`,
  ficheros no legibles o basura de descarga) no se copian al repositorio ni
  se listan en el manifest. Los pesos `tf_model.h5` (TensorFlow, no
  utilizados por el servicio) tampoco se copian ni se listan; si ya existían
  en el directorio de salida, se eliminan. `KEEP_H5=true` es una constante
  interna de `traduia-make-repo` para conservarlos, no una opción CLI.
- **Aditivo**: se ejecuta una vez por cada set que se quiera llevar,
  apuntando siempre al **mismo** directorio de salida. `whisper-small` solo
  se copia en la primera ejecución — **nunca se duplica**. El `mode` del
  manifest se detecta del contenido (`ct2` | `marian` | `both`). Re-ejecutar
  el mismo modo refresca los ficheros (idempotente, útil al actualizar
  modelos).
- **Hardlink vs copia**: se **autodetecta** comparando el sistema de ficheros
  de origen y destino — mismo filesystem → hardlinks (rápido); distinto
  (p.ej. escribir directo a un USB) → copia automática. `--copy` fuerza la
  copia opcionalmente.

### 4.3 Descarga directa de HuggingFace (`--fetch`)

Sin un directorio local de modelos, los modelos se pueden bajar directamente
de HuggingFace (aditivo, par a par); es el mismo mecanismo que emplea
`--full`:

```bash
# Solo Marian (whisper-small + los 10 pares marian):
traduia-make-repo --fetch --mode marian --output-dir /srv/export/traduia

# Solo optimizado/CT2 (pre-convertidos, sin conversión local):
traduia-make-repo --fetch --mode ct2 --output-dir /srv/export/traduia

# Ambos sets, marian primero (prioridad):
traduia-make-repo --fetch --mode all --output-dir /srv/export/traduia
```

- **Fuentes**: whisper-small desde `mijuanlo/whisper-small-ct2-int8`
  (fallback `Systran/faster-whisper-small`); marian desde
  `mijuanlo/opus-mt-{par}` (fallback `Helsinki-NLP/opus-mt-{par}`); ct2
  desde los repos **pre-convertidos** `mijuanlo/opus-mt-{par}-ct2-int8`
  (no hay conversión local). Si un repo pre-convertido no existe, se
  informa del par, el `manifest.json` se regenera igualmente (los pares ya
  descargados se conservan) y el comando termina con error: re-ejecutar
  `--fetch` reintenta los pares que faltan.
- **Requisito**: `--fetch` necesita el paquete Python `huggingface_hub` en el
  `python3` del sistema (`pip install huggingface_hub`); el resto de
  acciones solo usa la librería estándar.
- **Aditivo**: los pares ya completos en el directorio de salida se omiten;
  se puede ejecutar una vez por set (o con `all`) sobre un directorio ya
  generado. Tras `--fetch` se regenera el `manifest.json` (el `mode` se
  detecta del contenido, incluyendo `both`) y se escribe/actualiza el
  verificador `verify-models.py` (sección 2.3), igual que en el resto de
  acciones.
- **Combinable**: `--fetch` + `--wheels` + `--debs` sobre el mismo directorio de
  salida producen un repositorio completo (modelos + dependencias Python +
  paquetes del sistema) para una instalación totalmente offline.

### 4.4 Dependencias Python (--wheels) — opcional, recomendado

Los pasos anteriores exportan **solo los modelos**: la instalación seguirá
necesitando internet para las dependencias Python del venv (pip, fastapi,
torch, …). Para que el repositorio (HTTP o USB) permita una instalación
**100% offline**, se añaden también los wheels sobre el **mismo** directorio
de salida (aditivo, igual que los sets; re-ejecutar refresca los wheels):

```bash
traduia-make-repo --wheels --output-dir /srv/export/traduia
```

- `pip download` resuelve el **árbol completo de dependencias** (incluidas
  las transitivas) como **wheels binarios** (`--only-binary=:all:`), para
  **jammy (cp310)** y **noble (cp312)**, amd64 (`manylinux*`). La máquina que
  exporta solo necesita pip ≥ 20.3 (jammy/noble lo cumplen).
- **Versiones fijadas**: `faster-whisper==1.2.1` y `ctranslate2==4.8.2` se
  descargan con versión exacta (las mismas que instala
  `install-models-traduia`) para que la instalación sea reproducible. Un
  repositorio de wheels generado antes de este cambio no contendrá esas
  versiones exactas: la comprobación previa del instalador fallará
  (`Offline Python repository is incomplete…`) y el repositorio debe
  regenerarse con `traduia-make-repo --wheels` (o `--full`).
- **torch CPU** se descarga de su índice oficial
  (`https://download.pytorch.org/whl/cpu`), que ya aloja todas sus
  dependencias (y evita el torch CUDA de PyPI, ~10× mayor).
- La lista incluye explícitamente `exceptiongroup`, necesaria por `anyio` en
  **Python 3.10**: al terminar, el propio comando comprueba su presencia en
  `wheels/` y aborta con error si falta, de modo que no se genera nunca un
  repositorio de wheels (paquetes Python) 3.10 incompleto.
- Si alguna descarga de `pip download` falla, se muestra la salida de pip
  (últimas 60 líneas) junto al error, en lugar de descartarla.
- Los wheels quedan en `wheels/` y se incorporan al `manifest.json`
  (verificables con la sección 2.3, igual que los modelos); la acción
  también escribe/actualiza el verificador `verify-models.py`.
- Al instalar desde GVA/USB/LAN, `install-models-traduia` los detecta, los
  **valida antes de instalar** (sección 3.6) y los usa con
  `pip install --no-index --find-links` (más `pip check`). Sin wheels, avisa
  con `[WARN]` y las dependencias se toman de internet (comportamiento
  histórico); en cambio, si el repositorio **declara** wheels y estos no se
  pueden descargar ni verificar (caso HTTP), la instalación **aborta** con
  error en lugar de caer a internet.

### 4.5 Paquetes del sistema (--debs) — opcional, recomendado

Para una instalación **100% offline** el repositorio incluye los paquetes
de `debs-jammy.txt`/`debs-noble.txt`: TraduIA, instaladores zero-center,
Piper, voces, ONNX y dependencias estáticas. Se añaden sobre el **mismo**
directorio de salida:

```bash
# Ambas distribuciones (jammy y noble):
traduia-make-repo --debs --output-dir /srv/export/traduia

# Solo una distribución:
traduia-make-repo --debs --output-dir /srv/export/traduia --distro jammy
traduia-make-repo --debs --output-dir /srv/export/traduia --distro noble

# Con .deb locales para paquetes que aún no estén en lliurex.net:
traduia-make-repo --debs --output-dir /srv/export/traduia --distro all \
  --debs-dir-jammy /ruta/a/debs-jammy --debs-dir-noble /ruta/a/debs-noble

# Con un repositorio apt adicional (por ejemplo, paquetes no publicados):
traduia-make-repo --debs --output-dir /srv/export/traduia --distro jammy \
  --extra-repo-jammy https://repositorio.example/lliurex
```

- **Listas fijas**: `debs-jammy.txt` y `debs-noble.txt` contienen solo
  nombres de paquete; el generador elige la **versión máxima** disponible.
- **Fuentes por defecto**: `debs-sources.conf` usa `lliurex.net` y
  repositorios oficiales de Ubuntu. `--extra-repo-*` añade repositorios
  adicionales de forma opcional.
- **`--debs-dir-jammy` / `--debs-dir-noble`**: directorios planos con
  `.deb` locales para cada distro. Se usan cuando su versión es la máxima;
  el resto se descarga de lliurex.net/Ubuntu. No mezcles paquetes de jammy
  y noble en el mismo directorio.
- **`--extra-repo-jammy` / `--extra-repo-noble`**: añaden repositorios apt
  extra (repetibles) con el mismo layout que lliurex.net. Se sondean las
  suites `<distro>`, `<distro>-updates` y `<distro>-security`, y los
  componentes `main`/`universe`. Las fuentes por defecto siguen presentes y gana
  la versión máxima; en empate, la publicada. Admite `file://` y rutas
  locales.
- **Índice apt local**: cada `debs/<distro>/` incluye `Packages` y
  `Packages.gz` generados con `dpkg-scanpackages`. El repositorio es una
  fuente apt plana:
  ```text
  deb [trusted=yes] file:/ruta/traduia/debs/<distro> ./
  ```
- **Instalador**: se copian `install-offline.sh` y
  `copy-traduia-mirror.sh` al repositorio. `install-offline.sh` hace solo el
  bootstrap de `zero-lliurex-traduia` y `zero-lliurex-piper-tts-server` con
  un entorno apt temporal y delega en
  `traduia-config --text install --source <directorio>`; no modifica los
  repositorios del sistema. `copy-traduia-mirror.sh` replica el repositorio
  GVA.
- Regenera `manifest.json` (debs, `Packages`, listas, instalador y mirror
  indexados con size+sha256) y `verify-models.py`.
- Las dependencias del sistema no incluidas en las listas (python3-venv,
  kdialog, jq, lliurex-firefox-settings, …) deben estar disponibles en el
  equipo offline (caché apt, repositorios del aula o medios de instalación).
- Piper usa `Service=False`: no necesita estado N4D ni `set-configured`.
  TraduIA mantiene su estado vía `traduia-config`.

### 4.6 Publicación HTTP: requisitos del servidor

Para distribuir el repositorio por red (sección 3.1) solo se necesita una
máquina **servidor** que pueda servir ficheros estáticos por HTTP (nginx,
Apache, lighttpd, o un contenedor/servidor de ficheros cualquiera); no hace
falta ninguna herramienta de TraduIA en el servidor. El repositorio GVA
(`http://lliurex.net/recursos/ai/traduia`) ya publica este contenido
actualizado y puede replicarse con `copy-traduia-mirror.sh`. Los detalles de
la configuración web y de los clientes están en las secciones 3.1 y 3.4.

---

## 5. Apéndice — Referencia de comandos (salida de `--help`)

Las salidas siguientes son las literales de cada comando en el momento de
escribir este documento. Para los comandos traducidos se usa locale `C`;
`install-offline.sh` y `traduia` tienen textos fijos en castellano y
catalán, respectivamente.

### 5.1 `install-models-traduia` (sin parámetros / `--help`)

```text
Usage: install-models-traduia [options] [mode]

  (no parameters)  this help
  install           install the standard (Marian) model set from the
                    configured source (default: internet)
  optimized         install the optimized (CTranslate2) model set
                    (experimental); combinable with "install"
  all               install both model sets (Marian and optimized/CT2)
                    in the same run; Marian takes priority; combinable
                    with "install" and "optimized"
  --url <url>       repository base URL (contains manifest.json)
  --dir <path>      local repository directory (USB, mounted drive)
  --from <url|path> auto-detect: URL or local path
  --detect          print model set state (complete:* / partial / none)
  help, --help, -h  this help
```

### 5.2 `traduia-make-repo --help`

```text
Usage:
  traduia-make-repo <action> --output-dir <dir> [options]
  traduia-make-repo --help
  traduia-make-repo --version

Actions (exactly one):
  --export     Export models from a local directory
  --fetch      Download models from HuggingFace
  --wheels     Export the Python wheels
  --debs       Download the system packages
  --full       Build the complete offline repository

Common options:
  --output-dir <dir>   Output directory (required)
  --help, -h           Show this help and exit
  --version            Show version and script path and exit

Model options (--export, --fetch):
  --mode <ct2|marian|all>   Model set (required)
  --models-dir <dir>        Local models directory (required by --export)
  --copy                    Force copying instead of hardlinking (--export only)

Debs options (--debs, --full):
  --distro <jammy|noble|all>   Distribution (--debs only; default: all)
  --debs-dir-jammy <dir>       Flat directory with local .deb files for jammy
  --debs-dir-noble <dir>       Flat directory with local .deb files for noble
  --extra-repo-jammy <url>     Extra apt repository for jammy (repeatable)
  --extra-repo-noble <url>     Extra apt repository for noble (repeatable)

Notes:
  - Model export is additive: run it once per set in the same output directory.
    whisper-small is copied only on the first run.
    Hardlinks are used when source and destination share a filesystem; --copy forces copying.
  - --fetch requires python3 with huggingface_hub.
  - --wheels requires python3 with pip and network access.
  - --debs and --full require dpkg-dev (dpkg-scanpackages).
  - --full continues when a step fails and exits 1 at the end.
  - Positional arguments are not supported; use named options.
  - Extra repositories use a base URL with dists/<suite>/<component>/binary-amd64/Packages.gz.
    The tool probes <distro>, <distro>-updates and <distro>-security, and main/universe.
    lliurex.net and Ubuntu are always used; the highest version wins.
    Accepts http(s)://, file:// and local paths.

Output directory:
  Must be an ABSOLUTE path. These exact paths are rejected:
    / /usr /etc /var /home /root /opt /boot /dev /proc /sys /bin /sbin /lib
    /lib32 /lib64 /run /tmp /srv /media /mnt
  Any path inside these trees is also rejected:
    /usr /etc /boot /var /run /root /home /proc /sys /dev /bin /sbin /lib*
  Data paths such as /srv/export/traduia, /media/<user>/<usb>, /opt/<app> or /tmp/<dir> are fine.

The repository includes debs/<distro>/Packages and Packages.gz, install-offline.sh and the package lists.
  The repository also includes copy-traduia-mirror.sh.
```

### 5.3 `traduia-config help`

```text
Usage: traduia-config [command] [--disable-meta-checks]

  (no parameters)  interactive: detects the traduia package and offers
                    Install or Remove (only Install if not installed)
  install           preinstall + install traduia + postinstall
  install-package   install traduia using the prepared source
  configure         configure mode/source/Piper after packages are installed
  remove            ask about models/Piper + apt-get remove + cleanup
  preinstall        Q&A (mode/source/Piper/optimization) + markers
  postinstall       Piper/models + web entries (zero-center)
  reset-source      remove the saved installation source
  status            web entries status
  validate <dir|url>  quick models repository validation
  --mode <Client|Server>  installation mode (required with --yes)
  --source <internet|path|url>  packages and models source
  --piper / --no-piper   install the Piper TTS (TextToSpeech) text-to-speech reader or not
  --optimization yes|no  model optimization (yes=CT2, no=Marian; Server only)
  --yes             use defaults for unanswered questions
  --text            text interface instead of kdialog
  --disable-meta-checks  skip the LliureX metas check (web entries)
  help              this help
```

### 5.4 `install-offline.sh --help`

```text
Uso: sudo ./install-offline.sh [opciones]

Instala los paquetes base de TraduIA desde el repositorio offline de este
directorio y delega la configuración en traduia-config en modo texto.

Opciones:
  --client              TraduIA cliente (modo Client)
  --server              TraduIA servidor (modo Server)
  --piper               Instalar Piper TTS y todas las voces
  --no-piper            No instalar Piper TTS
  --optimization yes|no Optimización de modelos (yes=CT2, no=Marian)
  --yes                 Usar los defaults de traduia-config sin preguntar
  --help, -h            Esta ayuda

El origen es siempre este directorio; no se pregunta.
```

### 5.5 `copy-traduia-mirror.sh --help`

```text
Usage: copy-traduia-mirror.sh [options]

Mirror a TraduIA offline repository into a local directory.

Options:
  --source <url|dir>     Source repository (default: http://lliurex.net/recursos/ai/traduia)
  --output-dir <dir>     Destination directory (default: $PWD/traduia-mirror)
  --help, -h             Show this help and exit

The destination must be writable by the current user and must not be inside
system directories. Existing files with matching size and SHA256 are skipped.
Each file is verified while downloading and retried up to 3 times.

Examples:
  curl -fsSL http://lliurex.net/recursos/ai/traduia/copy-traduia-mirror.sh | bash
  bash copy-traduia-mirror.sh --output-dir /media/user/USB/traduia
```

### 5.6 `traduia --help`

```text
Ús: traduia [opcions]

  --console               fa les preguntes per consola (sense kdialog)
  --local                 usa el traduia_server.py al costat d'este llançador (clon del repositori)
  --disable-autoshutdown  manté el servidor en execució sense activitat (sense auto-apagat)
  --input-lang <es|ca>    idioma d'entrada del professor (omet la pregunta)
  --audio-source <valor>  font d'àudio (omet la pregunta):
                            mic | speakers | <nom-font-pulse>
  -h, --help              esta ajuda
```

### 5.7 `traduia-verify-models` / `verify-models.py`

Estas herramientas **no tienen opción `--help`** (su primer argumento, si no
es `--mode`, se interpreta como directorio). Su uso es:

```text
traduia-verify-models [--mode ct2|marian] [directorio]
python3 verify-models.py [--mode ct2|marian] [directorio]
```

- `directorio` por defecto: `/opt/ai/traduia/models` (`traduia-verify-models`)
  o el directorio actual (`verify-models.py`).
- `--mode ct2|marian` verifica solo whisper + ese set; falla si el set pedido
  no está en el manifest.
- Comportamiento y salidas: sección 2.3.
