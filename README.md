# BatteryWatch

App nativa de barra de menú para macOS que muestra en vivo la potencia que entra o sale de la batería. Swift + SwiftUI + IOKit, sin dependencias.

La barra muestra `BAT` y, opcionalmente, los vatios: positivos al cargar, negativos al descargar.

## Qué muestra

- Estado y potencia de la batería, en vivo: `(mV × mA) / 1 000 000`
- Consumo total del Mac y potencia que entra del adaptador
- `Amperage`, `InstantAmperage` y `Voltage`
- Datos del adaptador (`AdapterDetails`), ciclos y temperatura

A propósito, no incluye CPU, GPU, red, disco, ventiladores ni porcentaje de salud de la batería.

## Requisitos

- Un Mac con batería y macOS 14 o posterior (Liquid Glass a partir de macOS 26; antes, materiales estándar).
- Xcode 26 o posterior para compilar.

## Compilar

```sh
xcodebuild -project BatteryWatch.xcodeproj -scheme BatteryWatch \
  -configuration Release -derivedDataPath build build
open build/Build/Products/Release/BatteryWatch.app
```

La firma es local (*ad hoc*): no hace falta cuenta de desarrollador. Para usar **Abrir al iniciar sesión**, copia antes la app a `/Applications`.

## Notas

- Sin App Sandbox. Solo lectura, sin red.
- La potencia sale del SMC (`B0AC`, `B0AV`, `PSTR`, `PDTR`), que cambia cada segundo. `AppleSmartBattery` solo se renueva cada ~60 s y se usa como respaldo y para el resto de datos.
- Las claves del SMC y del registro no son una API documentada y pueden cambiar entre versiones de macOS.
- Consumo bajo: actualiza cada 2 s (configurable; cada 1 s con el popover abierto) y, con los W ocultos y el popover cerrado, no sondea.

## Licencia

[MIT](LICENSE)
