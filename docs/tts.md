# Lectura en voz alta (TTS)

El cliente web incluye un botón de lectura en el modo «Ver traducido». Cada
frase nueva se lee con la síntesis de voz del dispositivo (no en el
servidor). Empieza desactivado y solo lee las frases que lleguen a partir de
ese momento; no repite el historial ni se muestra en modo transcripción.

## Privacidad y limitaciones

- Por defecto solo se usan voces locales. Si el navegador únicamente ofrece
  voces en la nube, el botón aparece deshabilitado por privacidad.
- En Android e iOS la lectura se detiene cuando la pestaña pasa a segundo
  plano (limitación del navegador). En escritorio, Firefox y Chromium siguen
  leyendo con la pestaña oculta o la ventana minimizada.
- Si el cliente se abre en el mismo equipo que captura el audio del sistema
  (monitor), la lectura se deshabilita para no reinyectar su propia salida en
  la transcripción. Con captura de micrófono sí se permite.
- El motor de síntesis es compartido por el navegador: dos pestañas de
  TraduIA pueden cancelarse entre sí.

## Configuración en `traduia_server.py`

Política configurable en `traduia_server.py`:

- `TTS_ALLOW_CLOUD = False`: permite usar voces no locales (nube); por
  defecto solo se usan voces locales.
- `TTS_MOBILE_ENABLED = True`: permite la lectura en Android/iOS.
- `TTS_DEBUG_API = False`: expone `window.TraduiaTTS` en el cliente para
  depuración con DevTools. Debe permanecer `False` en los paquetes; para
  depurar una instalación se edita manualmente y se reinicia el servidor.

## Dependencias

`piper-tts-server` figura en `Suggests` (no se instala obligatoriamente). El
instalador de TraduIA permite marcarlo como opcional; en `traduia-config` el
default es Sí en modo Cliente y No en modo Servidor, y si Piper ya está
instalado no se pregunta y se conservan las voces actuales. La app
`zero-lliurex-piper-tts-server` se recomienda (`Recommends`) pero no es
obligatoria y usa `Service=False` (sin estado N4D). En escritorio Linux,
Firefox necesita `speech-dispatcher` y un motor de voz local; en Android/iOS
se usa el motor del sistema.

Para el comportamiento de los instaladores de Piper y TraduIA, ver
[`zero-installers-conds-piper-traduia.md`](zero-installers-conds-piper-traduia.md).

## Depuración

Con `TTS_DEBUG_API = True`, desde la consola del navegador:

```js
TraduiaTTS.state();
TraduiaTTS.setDebug({ allowCloud: true });
TraduiaTTS.setDebug({ localClient: true, capture: "monitor" });
TraduiaTTS.speak("Hello", "en");
TraduiaTTS.stop();
```
