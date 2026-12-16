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

Elegir:

- **TraduIA cliente** o **TraduIA servidor**.
- **Todo con todas las voces**.
- En cliente/servidor se pregunta si instalar Piper; si se acepta, se
  instalan todas las voces.

El instalador usa un entorno apt temporal en `/tmp` y no modifica
`/etc/apt` ni los repositorios del sistema. Al terminar avisa y ofrece
ejecutar `traduia-config`:

    sudo traduia-config

Si se acepta, en cliente/servidor se pasa automáticamente el modo y el
origen USB a `traduia-config configure`; si se declina, no se guarda nada y
la configuración queda pendiente. En “Todo con todas las voces”,
`traduia-config` pregunta modo y origen. Si se ejecuta la configuración, los
modelos quedan instalados y el sistema configurado, sin necesidad de
Internet.

`traduia-config` usa **GVA** como origen por defecto. Para instalar desde el
USB, elegir **USB (Advanced)** en el diálogo de origen.

> En el diálogo de origen USB de `traduia-config` puedes seleccionar
> `manifest.json` o la carpeta del repositorio; también se acepta cualquier
> fichero dentro del repo (por ejemplo `debs/<codename>/Packages`).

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
- En modo Servidor se seguirá preguntando la optimización de modelos
  (Marian/Optimized) si no hay una elección previa.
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
