# Android 11 Go (Bliss OS 14.10.3 FOSS + Kernel 6.6 LTS) para Canaima / ECS TR10RS1

ROM optimizada basada en **Bliss OS 14.10.3 Go FOSS (Android 11 `x86_64`, API 30)** + **Kernel Linux 6.6 LTS (`Darkmatter-kernel crimson`, Clang + ThinLTO)** con **Intel Houdini 11 (`armeabi-v7a` + `arm64-v8a`)**, adaptada al procesador **Intel Atom Z3735F** (Bay Trail Silvermont SSE4.2) y **1 GB de RAM** de la tablet **Canaima / ECS TR10RS1 (`TR10RS1_1`)**.

> **ADVERTENCIA:** Proyecto exclusivo para la tablet **Canaima / ECS TR10RS1 (`baylake` / `TR10RS1_1`)**. **NO flashear en la TR10CS1** ni en otros modelos (riesgo de brick).

## Características principales
- **Android 11 Go Edition (`ro.config.low_ram=true`) sin GApps propietarios:** incluye **microG 0.3.18** con *Signature Spoofing* nativo, **Chromium WebView 129 (`x86`+`x86_64`)** en modo *single-process*, **Aurora Store 4.8.6**, **Via Browser**, **NewPipe 0.29.3** y **Rootless Launcher3 Go (`L3GO` v3.9.1)**.
- **Intel Houdini 11 (`armeabi-v7a` + `arm64-v8a`):** traducción binaria ARM 32-bit y 64-bit compatible con SSE4.2 (sin AVX) integrada directamente en `/system` con registro automático en `binfmt_misc`.
- **Kernel 6.6 LTS (`Darkmatter-kernel crimson`, Clang + ThinLTO con non-LTO en cámaras):**
  - Todos los 35 parches de hardware verificados de TR10RS1: táctil **Goodix GT9271** (ACPI SSDT + SUS GPIO 3), retroiluminación **LPSS PWM0** (32 kHz + anti-pantallazos blancos + fix `brightness==0` tras `s2idle`), audio **`bytcr_rt5640`** (SSP0-AIF1, 25 MHz MCLK, DMIC1 en IN1P, jack 3.5mm en SUS GPIO 27 + fix XRUN `2048`), Wi-Fi/BT **`RTL8723BS`** estable (sin LPS/IPS ni `-dd`), cámaras duales **AtomISP2400** (`ov2680` `/dev/video0` + `gc0310` `/dev/video1`), **Micro-USB OTG Host + fix LED rojo** (`SUS GPIO 26`), calibración **AXP288 Fuel Gauge** (`6456 mAh` + curva `RS1_TCL_8100`), acelerómetro **BMA222E** y filtro del botón fantasma `event6`.
  - Requisitos nativos de Android 11 habilitados: **eBPF**, **PSI LMKD** (sin `cgroup_disable=pressure`), **`binderfs`**, **SquashFS ZSTD multi-núcleo** (`system.sfs` cabe holgadamente en la partición `/system` de 2.0 GiB) y **ZRAM LZ4 de 768 MiB + MGLRU**.
- **Optimización extrema para 1 GB RAM:** eliminación de daemons inexistentes (`powerbtnd`, `rild`, `gnss`, `cas`, `thermalservice`, `thermal-daemon`, `rtk_hciattach`), Recents Go 16-bit (`RGB_565`, escala `0.25/0.20`), cachés HWUI calibradas para `1280x800`, animación original de carga apagada TR10RS1 y AdGuard DNS sin consumo de RAM.
- **Compatible con `droidboot`:** `boot.img` estándar (`ANDROID!`, page size 2048), tabla GPT `partition.tbl` y `system.img` en **Android Sparse v1.0** sin chunks `FILL 0xCAC2`.

## Compilación en GitHub Actions
1. Crea un repositorio en GitHub con el contenido de esta carpeta (`TR10RS1-Android-11-Go`).
2. En **Actions**, ejecuta **`Build ROM Android 11 Go (TR10RS1)`** (`workflow_dispatch`).
3. Descarga `ROM.ANDROID.11.GO.TR10RS1.zip` desde los **Artifacts** y flashea con `flash_tr10rs1.bat` (Windows) o `flash_tr10rs1.sh` (Linux).
