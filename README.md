# TraduIA

TraduIA permite realizar traducciones automáticas en tiempo real desde el
sonido del sistema o el micrófono hacia un cliente web que muestra las
traducciones, soportando múltiples idiomas.

## Qué hace

- Captura el audio del sistema o del micrófono y lo transcribe.
- Traduce la transcripción en tiempo real.
- Sirve un cliente web donde cada usuario ve las traducciones en su idioma.
- Puede vocalizar las traducciones en el cliente web con voces locales del
  dispositivo (lectura en voz alta opcional, desactivada por defecto).
- Funcionamiento privado: el procesamiento de audio, transcripción,
  traducción y voz se realiza en el equipo o en el servidor local, sin
  utilizar servidores externos.

## Idiomas

- **Origen**: español y valenciano/catalán.
- **Traducciones**: inglés, francés, alemán, ruso, árabe, ucraniano, rumano e
  italiano.

## Arquitectura de despliegue

Un equipo actúa como servidor: captura el audio, carga los modelos,
transcribe, traduce y sirve el cliente web. El resto de equipos pueden
funcionar como clientes ligeros: no necesitan modelos y acceden al servidor
del área de conectividad. En aulas y despliegues grandes se recomienda un
servidor por área y el resto de equipos como clientes.

## Distribución offline

TraduIA puede instalarse sin conexión a Internet desde un repositorio
autocontenido con los modelos, dependencias y paquetes necesarios. Puede
distribuirse en USB o publicarse por HTTP en la LAN para desplegar el
servidor y los clientes de un aula sin salida a Internet.

## Documentación

- `docs/readme.md` — guía mínima: repositorio en un USB, despliegue por LAN
  y despliegue masivo.
- `docs/howto-export-models.md` — guía completa (creación del repositorio,
  instalación y referencia de comandos).
- `docs/zero-installers-conds-piper-traduia.md` — comportamiento de los
  instaladores Piper y TraduIA.
- `docs/tts.md` — notas técnicas de la lectura en voz alta (TTS).

## Requisitos

- Ubuntu jammy (22.04) o noble (24.04) con los repositorios de LliureX
  actualizados.
- Dependencias del sistema: `python3-venv`, `kdialog`, `jq`,
  `lliurex-firefox-settings`, `zero-center`/`epi-gtk` (detalle completo en
  `debian/control`).
