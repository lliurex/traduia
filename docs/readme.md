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

Guía completa: [`howto-export-models.md`](howto-export-models.md).
