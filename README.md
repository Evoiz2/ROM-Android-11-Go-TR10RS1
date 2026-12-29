# Android 11 Go para Canaima / ECS TR10RS1

ROM personalizada basada en **Android-x86 11 (`r-x86` 32-bit, API 30)** con perfil **Android 11 Go Edition** y **Kernel Linux 6.6 LTS** compilado con **Clang + ThinLTO**, adaptada específicamente al procesador **Intel Atom Z3735F** (Bay Trail, SSE4.2) y **1 GB de RAM** de la tablet **Canaima / ECS TR10RS1 (`baylake` / `TR10RS1_1`)**.

> **ADVERTENCIA:** Proyecto exclusivo para la tablet **Canaima / ECS TR10RS1 (`TR10RS1_1`)**. **No flashear en la TR10CS1** ni en otros modelos (riesgo de daño irreversible).

## Características principales

- **Android 11 Go Edition (`ro.config.low_ram=true`) de 32 bits (`x86`):** base `r-x86` sin GApps propietarios, optimizada para reducir el consumo de memoria frente a builds de 64 bits, con tema oscuro nativo activo desde el primer inicio y renderizado `SkiaGL` ajustado para Intel HD Gen7.
- **Kernel Linux 6.6 LTS dedicado y reproducible:** compilado desde el fork propio pineado por commit SHA exacto ([`Evoiz2/kernel-tr10rs1-6.6`](https://github.com/Evoiz2/kernel-tr10rs1-6.6), rama `tr10rs1-6.6`, tag `tr10rs1-6.6-r1`), con fragmento específico de Android 11 (`eBPF`, `PSI` LMKD + compatibilidad `workingset_refault`, `binderfs`, `SquashFS ZSTD/LZ4`, `NR_CPUS=4`, `HZ_300` y `KERNEL_LZ4`).
- **Soporte completo de hardware TR10RS1 verificado:**
  - **Suspensión profunda `S0i3` con Wi-Fi activo:** `mei_txe` en D3 sin abortos NETLINK (`TR10RS1_MEI_NO_UEVENT`) y `rtl8723bs` con suspensión silenciosa y reconexión automática limpia al despertar (`TR10RS1_SILENT_SUSPEND`).
  - **Pantalla eDP y retroiluminación LPSS PWM0:** apagado limpio a ciclo 0 % antes de deshabilitar PWM (`TR10RS1_PWM_LPSS_ZERO_OFF`), eliminando parpadeos blancos y pantallas negras iluminadas tras suspender.
  - **Táctil Goodix GT9271:** inyección ACPI SSDT (`goodix_gt9271.aml`) + configuración de pinmux/IRQ en `pinctrl-baytrail` (SUS GPIO 3).
  - **Cámaras duales AtomISP2400:** trasera **OV2680** (`/dev/video0`) y frontal **GC0310** (`/dev/video1`) con multi-open, balance de blancos/saturación MACC en hardware y `hmm_bo` con reclaim para 1 GB de RAM.
  - **Audio `bytcr_rt5640`:** altavoz, detección de auriculares 3.5 mm (SUS GPIO 27) y micrófono DMIC1 con divisor de reloj de fábrica.
  - **Micro-USB Dual-Role:** modo dispositivo ADB/MTP (`DWC3`) y modo OTG Host (`xHCI` + `TUSB1210` + `extcon-axp288`).
  - **PMIC AXP288 y controles:** Fuel Gauge calibrado (`6456 mAh`, curva OCV `RS1_TCL_8100`, caché por `boottime` + refresco instantáneo del porcentaje al despertar), cargador (`VHOLD=4.1V`), acelerómetro `BMA222E` y botón Power con debounce de 60 ms al soltar.
  - **Reinicio directo a Droidboot/Recovery:** corrección UTF-16 NUL en `efibc` (`adb reboot bootloader` / `recovery` funcionales desde el sistema).
- **Optimización para 1 GB de RAM:** ZRAM `lz4` de **768 MiB** (4 streams, `vm.swappiness=60`, MGLRU + PSI LMKD), cachés HWUI calibradas (`32/16/4`), frecuencia mínima de GPU `312 MHz`, eliminación de daemons innecesarios, servicios de ubicación residentes de microG deshabilitados y AdGuard DNS.
- **Aplicaciones FOSS y compatibilidad ARM:** **Intel Houdini 11** (`armeabi-v7a` 32-bit compatible con SSE4.2), **microG 0.3.18** con *Signature Spoofing*, **Google Android System WebView 122** (`x86`), **AOSP `Launcher3QuickStepGo`** como launcher único (Inicio + Recientes ligeros), **Simple Keyboard**, **Aurora Store**, **Via Browser** y **NewPipe 0.29.3**.
- **Empaquetado compatible con `droidboot`:** `boot.img` estándar (`ANDROID!`, page size 2048), tabla GPT `partition.tbl` y `system.img` en formato **Android Sparse v1.0**.

## Compilación en GitHub Actions

1. Ve a la pestaña **Actions** del repositorio.
2. Ejecuta manualmente **`Build ROM Android 11 Go (TR10RS1)`** (`workflow_dispatch`). Opcionalmente puedes pasar un `kernel_artifact_run_id` para reutilizar un kernel ya compilado.
3. Descarga `ROM-Android-11-Go-TR10RS1` desde **Artifacts** (o `tr10rs1-a11-boot-img` para pruebas rápidas de kernel).

## Instalación

1. Extrae el archivo `ROM.ANDROID.11.GO.TR10RS1.zip`.
2. Inicia la tablet en modo **Droidboot** (`adb reboot bootloader` o `Volumen+` + `Power`).
3. Ejecuta el script de instalación (`flash_tr10rs1.bat` en Windows o `flash_tr10rs1.sh` en Linux). Usa el modo actualización (`--update`) si actualizas sobre la misma base y deseas conservar tus datos.

## Repositorios relacionados y créditos

- **Kernel 6.6 LTS para TR10RS1:** [Evoiz2/kernel-tr10rs1-6.6](https://github.com/Evoiz2/kernel-tr10rs1-6.6)
- **Versión Android 8.1 Go:** [Evoiz2/ROM-Android-8.1-Go-TR10RS1](https://github.com/Evoiz2/ROM-Android-8.1-Go-TR10RS1)
- **Referencias base:** Android-x86 11 (`r-x86`), [Darkmatter-kernel](https://github.com/hmtheboy154/Darkmatter-kernel) y los aportes de particionado/Droidboot de [PotatoCharge/ROM-Android-6.0-TR10RS1](https://github.com/PotatoCharge/ROM-Android-6.0-TR10RS1).
