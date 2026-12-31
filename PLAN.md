# Plan — mando para TV Sony BRAVIA (iPhone + iPad)

App 100 % gratuita, sin anuncios ni rastreo, con todo lo que la app de referencia
cobra, y un "Invítame a un café" opcional.

Aquí va el porqué y lo que falta. Lo hecho y probado está en `README.md` → Estado;
las reglas de trabajo y el reparto de modelos, en `CLAUDE.md`.

## 1. Qué hace la app de referencia

### Protocolo (todo público y documentado por Sony)
- **Descubrimiento:** SSDP `M-SEARCH` (`ssdp:discover`), más IP manual e historial de IPs.
- **Autenticación:** PIN de 4 dígitos (`/sony/accessControl` → `actRegister`, con cookie
  `auth` que se refresca) o Pre-Shared Key (cabecera `X-Auth-PSK`).
- **Teclas:** IRCC por SOAP (`urn:schemas-sony-com:service:IRCC:1#X_SendIRCC`), con
  los códigos sacados de `getRemoteControllerInfo`.
- **API REST JSON-RPC** (`/sony/system`, `/sony/audio`, `/sony/avContent`, `/sony/appControl`,
  `/sony/videoScreen`, `/sony/encryption`):
  `getPowerStatus/setPowerStatus`, `getSystemInformation`, `getInterfaceInformation`,
  `getVolumeInformation/setAudioVolume/setAudioMute`, `getPlayingContentInfo`,
  `getCurrentExternalInputsStatus`, `getApplicationList/setActiveApp`,
  `getTextForm/setTextForm`, `getLEDIndicatorStatus/setLEDIndicatorStatus`,
  `getPowerSavingMode/setPowerSavingMode`, `getWolMode/setWolMode`, `requestReboot`.

### Funciones gratuitas en la app de referencia
D-Pad y TouchPad por gestos, volumen y canales (lado configurable), Input/Options,
teclado numérico, entrada de texto, conexión (SSDP, IP manual, PIN, PSK, historial,
reconexión automática, "Force Mode"), háptica, pantalla siempre encendida, modo
claro/oscuro, idiomas, diagnóstico (envío por email), información del sistema,
reiniciar la TV, LED, onboarding.

### Funciones de pago (las de PRO/Premium) → en la nuestra, gratis
| De pago allí | Cómo hacerlo aquí |
|---|---|
| Function Keys (todas las teclas IRCC, personalizables) | Rejilla con los códigos de `getRemoteControllerInfo`, que el usuario puede reordenar |
| Shortcuts (abrir apps de la TV, sincronizar, reordenar, ocultar) | `getApplicationList` + `setActiveApp`, con lista editable |
| Varias TVs | Lista de TVs guardadas y selector |
| Siri: encender/apagar, subir/bajar volumen con paso configurable, HDMI 1–4, abrir app 1–4 | App Intents + App Shortcuts (sin las intents antiguas de SiriKit) |
| Temas de color | Paleta de acentos en SwiftUI |
| Estado de la TV | Panel con encendido, entrada, volumen, contenido en reproducción y red |
| Apple Watch | App de watchOS que manda las órdenes a través del iPhone con WatchConnectivity |
| Widgets | Widgets interactivos (WidgetKit + AppIntent) y controles del Centro de Control (iOS 18) |
| Sin anuncios | No hay anuncios |

### Lo que se quita
AdMob, AppLovin, Facebook Audience Network, Vungle, Firebase (Analytics, Crashlytics,
Remote Config, A/B), ATT y SKAdNetwork, anuncios con recompensa, avisos para valorar
la app, el muro de pago y el aviso de notificaciones. En total, unos 11 frameworks
menos y nada de rastreo. La ficha de privacidad queda en "Datos no recopilados".

## 2. Decisiones técnicas (las más simples que funcionan)

- **SwiftUI**, iOS 17+ y **un solo target universal**. El iPad usa la misma UI escalada
  (`horizontalSizeClass == .regular` → ×1,6); en pantallas anchas, mando y teclado a la vez.
- **Sin dependencias de terceros.** `URLSession` para la API REST y el SOAP,
  `Network.framework` para Bonjour, StoreKit 2 para el café y `@AppStorage`/`Codable`
  para la configuración. La cookie del PIN y la PSK, en el llavero.
- **Todo en el target de la app** (`Sources/TV.swift`, `Discovery.swift`, `App.swift`,
  `Remote.swift`). El paquete compartido `BraviaCore` solo hará falta con Siri, widgets o el
  Watch (§4, punto 15).
- **Descubrimiento sin multicast:** Bonjour `_googlecast._tcp` más barrido de la subred
  con `getInterfaceInformation`. SSDP se descartó: pide un entitlement a Apple y no aporta nada.
- **Nombre:** sin "Sony" ni "BRAVIA" (guía 5.2.1). En la descripción, solo como compatibilidad.
- **Código y recursos propios:** solo la documentación pública de Sony (BRAVIA IP Control /
  REST API). No se copia nada de otras apps.

## 3. "Invítame a un café"

Hacerlo con **StoreKit 2 y 3 productos consumibles** (café, café con bollo y
desayuno), sin desbloquear nada. Apple exige IAP para las propinas digitales dentro
de la app (guía 3.1.1). Con el Small Business Program, Apple se queda el 15 %.
Va en una banda de Atajos y arriba en Configuración, sin popups (#44). Un enlace externo (Ko-fi o Buy Me a
Coffee) solo se puede usar en el escaparate de EE. UU., así que no compensa al principio.

## 4. Hoja de ruta

Publicadas: 1.0 (noviembre de 2026), 2.0.0 (18/11/2026) y 2.1.0 (en revisión). Ya hecho de
la lista que salió tras la 1.0: arreglos 1.0.1 (1-7), mantener pulsado (8), teclado de texto (9),
entradas reales (11), barra de volumen (12), pantalla encendida y háptica (13), Dynamic Type y
VoiceOver (14), estado en la cabecera (16), Liquid Glass (21) e iOS 17 (22).

Pendiente (cada punto lleva su issue al empezarlo):

10. Encender desde apagado total con Wake-on-LAN (el registro ya pide la función `WOL`).
15. Siri, Centro de Control y widgets con App Intents (exige sacar `TV` a un paquete compartido).
17. Todas las teclas de `getRemoteControllerInfo` en una rejilla reordenable.
18. TouchPad por gestos.
19. Apagar la pantalla, ahorro de energía, LED y reinicio (`setPowerSavingMode`, `requestReboot`).
20. Apple Watch (depende del 15).
23. Temas de color.
24. Force Mode (enviar una tecla aunque la tele no la anuncie) y un onboarding corto.
