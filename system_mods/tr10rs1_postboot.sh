#!/system/bin/sh
# Post-boot setup para Canaima TR10RS1 (Android 11 Go 32-bit + Kernel 6.6 LTS)
# 1) Enlaza USB ConfigFS (dwc3.0.auto) y mantiene ADB USB + Wi-Fi (5555) activo
# 2) Carga módulos de cámara AtomISP2400 + sensores OV2680 / GC0310
# 3) Aplica optimizaciones Go 1 GB RAM (WebView single-process, ActivityManager, Doze, animaciones, permisos)
# 4) Verifica registro de Intel Houdini 11 (ARMv7 32-bit) en binfmt_misc y desactiva Wi-Fi power_save
# 5) Configura AdGuard DNS sin consumo de RAM y reaplica rutas ALSA bytcr-rt5640 (altavoces + HP + DMIC1)

stop powerbtnd 2>/dev/null || true
stop thermal-daemon 2>/dev/null || true
stop rtk_hciattach 2>/dev/null || true
stop console 2>/dev/null || true

# Reducir escrituras innecesarias y micro-tirones I/O en la eMMC (/data)
mount -o remount,noatime,nodiratime,commit=60 /data 2>/dev/null || true

# Fluidez multimedia y GPU Bay Trail (descartar frames tardíos en 720p, GPU min RP1 312 MHz, SurfaceFlinger en 0-3)
setprop sys.media.vdec.drop 1
echo 312 > /sys/class/drm/card0/gt_min_freq_mhz 2>/dev/null || true
for _sfp in surfaceflinger android.hardware.graphics.composer@2.1-service.drmfb; do
    _pid=$(pidof "$_sfp" 2>/dev/null)
    [ -n "$_pid" ] && echo "$_pid" > /dev/cpuset/foreground/tasks 2>/dev/null || true
done

# 1) Activar USB ConfigFS (ADB) INMEDIATAMENTE con detección dinámica de UDC
setprop service.adb.tcp.port 5555
UDC=$(ls /sys/class/udc 2>/dev/null | head -n 1)
if [ -n "$UDC" ]; then
    setprop sys.usb.controller "$UDC"
    setprop sys.usb.configfs 1
    setprop persist.sys.usb.config adb
    setprop sys.usb.config adb
    start adbd 2>/dev/null || true
    sleep 1
    if [ -z "$(cat /config/usb_gadget/g1/UDC 2>/dev/null)" ]; then
        if [ ! -L /config/usb_gadget/g1/configs/b.1/f1 ]; then
            echo adb > /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration 2>/dev/null || true
            ln -s /config/usb_gadget/g1/functions/ffs.adb /config/usb_gadget/g1/configs/b.1/f1 2>/dev/null || true
        fi
        echo "$UDC" > /config/usb_gadget/g1/UDC 2>/dev/null || true
    fi
fi

# 2) Cargar módulos de cámara AtomISP2400 + sensores OV2680 / GC0310 tras montar /system/lib/firmware
if [ ! -e /dev/video0 ]; then
    modprobe ov2680 2>/dev/null || true
    modprobe atomisp-gc0310 2>/dev/null || true
    modprobe atomisp 2>/dev/null || true
fi

# 3) Aplicar ajustes de sistema cuando ActivityManager / SettingsProvider estén listos
i=0
while [ $i -lt 60 ]; do
    if settings put global device_provisioned 1 2>/dev/null; then
        settings put secure user_setup_complete 1
        settings put global adb_enabled 1
        settings put global development_settings_enabled 1
        settings put global enable_freeform_support 0
        # Evitar apertura accidental de Cámara por doble toque/rebote en botón Power
        settings put secure camera_double_tap_power_gesture_disabled 1
        if [ "$(settings get global tr10rs1_a11_init)" != "1" ]; then
            settings put global window_animation_scale 0.25
            settings put global transition_animation_scale 0.25
            settings put global animator_duration_scale 0.35
            settings put global webview_multiprocess 0
            settings put global activity_manager_constants "max_cached_processes=1,content_provider_retain_time=5000,service_max_inactivity=300000"
            settings put secure location_mode 0
            settings put secure screensaver_enabled 0
            settings put secure enabled_notification_assistant ""
            settings put secure autofill_service null
            settings put global wifi_networks_available_notification_on 0
            settings put global wifi_connected_mac_randomization_enabled 0
            settings put global wifi_sleep_policy 2
            settings put global device_idle_constants "light_after_inactive_to=120000,light_pre_idle_to=180000,light_idle_to=300000,inactive_to=300000,sensing_to=60000,locating_to=15000,motion_inactive_to=180000,idle_after_inactive_to=300000"
            settings put system screen_off_timeout 60000
            settings put system accelerometer_rotation 1
            # Tema oscuro por defecto desde el primer arranque (junto a config_defaultNightMode=2 en RRO)
            settings put secure ui_night_mode 2
            cmd uimode night yes >/dev/null 2>&1 || true
            setprop persist.sys.timezone America/Caracas
            settings put global tr10rs1_a11_init 1
        fi
        if [ "$(settings get global tr10rs1_a11_init_v2)" != "1" ]; then
            settings put global window_animation_scale 0.35
            settings put global transition_animation_scale 0.35
            settings put global animator_duration_scale 0.40
            settings put global activity_manager_constants "max_cached_processes=1,content_provider_retain_time=5000,service_max_inactivity=300000"
            settings put global wifi_connected_mac_randomization_enabled 0
            settings put global tr10rs1_a11_init_v2 1
        fi
        if [ "$(settings get global tr10rs1_a11_init_v3)" != "1" ]; then
            settings put global window_animation_scale 0.25
            settings put global transition_animation_scale 0.25
            settings put global animator_duration_scale 0.35
            settings put secure screensaver_enabled 0
            settings put global wifi_networks_available_notification_on 0
            settings put global tr10rs1_a11_init_v3 1
        fi
        # Desactivar USAP pool (elimina 18 procesos usap64/usap32 ociosos = ~45-60 MB RAM real)
        device_config put runtime_native usap_pool_enabled false >/dev/null 2>&1 || true
        # Fijar límite real de procesos cacheados en Android 11 vía DeviceConfig (32 -> 1)
        device_config put activity_manager max_cached_processes 1 >/dev/null 2>&1 || true
        device_config put activity_manager bg_auto_restrict_min_pss_kb 24576 >/dev/null 2>&1 || true
        # Evitar MAC randomization en RTL8723BS
        settings put global wifi_connected_mac_randomization_enabled 0 2>/dev/null || true
        # Activar Google WebView x86 (122) y desactivar WebView multiprocess (detiene webview_zygote y ahorra ~15-20 MB PSS)
        cmd webviewupdate set-webview-implementation com.google.android.webview >/dev/null 2>&1 || true
        cmd webviewupdate disable-multiprocess >/dev/null 2>&1 || true
        # Activar Simple Keyboard (FOSS ~5 MB bajo demanda en vez de LatinIME ~19 MB residente)
        # Esperar a que InputMethodManagerService registre el paquete antes de llamar a ime enable/set
        k=0
        while [ $k -lt 20 ]; do
            if ime list -a 2>/dev/null | grep -q "rkr.simplekeyboard.inputmethod"; then
                ime enable rkr.simplekeyboard.inputmethod/.latin.LatinIME >/dev/null 2>&1 || true
                ime set rkr.simplekeyboard.inputmethod/.latin.LatinIME >/dev/null 2>&1 || true
                break
            fi
            sleep 2
            k=$((k + 1))
        done
        settings put secure enabled_input_methods "rkr.simplekeyboard.inputmethod/.latin.LatinIME" 2>/dev/null || true
        settings put secure default_input_method "rkr.simplekeyboard.inputmethod/.latin.LatinIME" 2>/dev/null || true
        # Desactivar NotificationAssistant y Autofill (libera android.ext.services ~10-18 MB en reposo)
        settings put secure enabled_notification_assistant "" 2>/dev/null || true
        settings put secure autofill_service null 2>/dev/null || true
        pm disable android.ext.services/.notification.Assistant >/dev/null 2>&1 || true
        pm disable android.ext.services/.autofill.InlineSuggestionRenderServiceImpl >/dev/null 2>&1 || true
        # Desactivar los 3 servicios de ubicación residentes de microG (tablet sin GPS; ahorra ~30-33 MB RAM
        # en reposo manteniendo Signature Spoofing 6/6 y microG operativo bajo demanda para apps)
        pm disable com.google.android.gms/org.microg.gms.location.provider.FusedLocationProviderService >/dev/null 2>&1 || true
        pm disable com.google.android.gms/org.microg.gms.location.provider.NetworkLocationProviderService >/dev/null 2>&1 || true
        pm disable com.google.android.gms/org.microg.gms.location.provider.GeocodeProviderService >/dev/null 2>&1 || true
        # Fijar único launcher AOSP Launcher3QuickStep (Home + Recents en 1 solo proceso: ahorra ~27-36 MB RAM)
        cmd role add-role-holder --user 0 android.app.role.HOME com.android.launcher3 >/dev/null 2>&1 || true
        # Deshabilitar componentes sin uso de QuickStep (modo AOSP Android 11 Go: sin puntos de notificación, AddItemActivity ni providers extra)
        pm disable com.android.launcher3/.notification.NotificationListener >/dev/null 2>&1 || true
        pm disable com.android.launcher3/.dragndrop.AddItemActivity >/dev/null 2>&1 || true
        pm disable com.android.launcher3/com.android.quickstep.LauncherSearchIndexablesProvider >/dev/null 2>&1 || true
        pm disable com.android.launcher3/.testing.TestInformationProvider >/dev/null 2>&1 || true
        if dumpsys activity activities 2>/dev/null | grep -q "ResolverActivity"; then
            am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1 || true
        fi
        # Conceder permisos de almacenamiento y cámara a Galería AOSP y Cámara
        pm grant com.android.gallery3d android.permission.READ_EXTERNAL_STORAGE 2>/dev/null || true
        pm grant com.android.gallery3d android.permission.WRITE_EXTERNAL_STORAGE 2>/dev/null || true
        pm grant com.android.camera2 android.permission.CAMERA 2>/dev/null || true
        pm grant com.android.camera2 android.permission.RECORD_AUDIO 2>/dev/null || true
        pm grant com.android.camera2 android.permission.READ_EXTERNAL_STORAGE 2>/dev/null || true
        pm grant com.android.camera2 android.permission.WRITE_EXTERNAL_STORAGE 2>/dev/null || true
        # Evitar que Aurora Store quede residente en segundo plano (~23 MB RAM)
        cmd appops set com.aurora.store RUN_IN_BACKGROUND ignore 2>/dev/null || true
        # Compilar en segundo plano el perfil caliente de NewPipe (reduce ~63% CPU y temperatura en 720p)
        (sleep 50; cmd package compile -m speed-profile org.schabi.newpipe >/dev/null 2>&1 || true) &
        break
    fi
    sleep 2
    i=$((i + 1))
done

# 4) Reasegurar ADB TCP 5555, Wi-Fi sin power_save e Intel Houdini 11 (ARMv7 32-bit) en binfmt_misc
setprop service.adb.tcp.port 5555
iw dev wlan0 set power_save off 2>/dev/null || true
# Reaplicar power_save off tras asociación inicial de wpa_supplicant (evita caídas en RTL8723BS)
(sleep 15; iw dev wlan0 set power_save off 2>/dev/null || true; sleep 25; iw dev wlan0 set power_save off 2>/dev/null || true) &
# Limpiar WdtCounter UEFI (evita acumulación del contador del watchdog de BIOS)
if [ -d /sys/firmware/efi/efivars ]; then
    mount -t efivarfs efivarfs /sys/firmware/efi/efivars 2>/dev/null || true
    WDT_VAR="/sys/firmware/efi/efivars/WdtCounter-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"
    [ -e "$WDT_VAR" ] && printf '\x07\x00\x00\x00\x00\x00\x00\x00' > "$WDT_VAR" 2>/dev/null || true
fi
if [ "$(getprop persist.sys.nativebridge)" != "1" ]; then
    setprop persist.sys.nativebridge 1
fi
[ -d /proc/sys/fs/binfmt_misc ] || mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc 2>/dev/null || true
if [ ! -e /proc/sys/fs/binfmt_misc/arm_exe ] && [ -r /system/etc/binfmt_misc/arm_exe ]; then
    cat /system/etc/binfmt_misc/arm_exe > /proc/sys/fs/binfmt_misc/register 2>/dev/null || true
    cat /system/etc/binfmt_misc/arm_dyn > /proc/sys/fs/binfmt_misc/register 2>/dev/null || true
fi

# 5) AdGuard DNS por defecto para todas las redes Wi-Fi (0 MB RAM, desactivable con persist.tr10rs1.adguard_dns=0)
if [ "$(getprop persist.tr10rs1.adguard_dns)" != "0" ]; then
    iptables -t nat -C OUTPUT ! -o lo -p udp --dport 53 -j DNAT --to-destination 94.140.15.15:53 2>/dev/null || {
        iptables -t nat -A OUTPUT ! -o lo -p udp --dport 53 -m statistic --mode nth --every 2 --packet 0 -j DNAT --to-destination 94.140.14.14:53 2>/dev/null || true
        iptables -t nat -A OUTPUT ! -o lo -p udp --dport 53 -j DNAT --to-destination 94.140.15.15:53 2>/dev/null || true
        iptables -t nat -A OUTPUT ! -o lo -p tcp --dport 53 -j DNAT --to-destination 94.140.14.14:53 2>/dev/null || true
    }
    ip6tables -t nat -C OUTPUT ! -o lo -p udp --dport 53 -j DNAT --to-destination "[2a10:50c0::ad2:ff]:53" 2>/dev/null || {
        ip6tables -t nat -A OUTPUT ! -o lo -p udp --dport 53 -m statistic --mode nth --every 2 --packet 0 -j DNAT --to-destination "[2a10:50c0::ad1:ff]:53" 2>/dev/null || true
        ip6tables -t nat -A OUTPUT ! -o lo -p udp --dport 53 -j DNAT --to-destination "[2a10:50c0::ad2:ff]:53" 2>/dev/null || true
        ip6tables -t nat -A OUTPUT ! -o lo -p tcp --dport 53 -j DNAT --to-destination "[2a10:50c0::ad1:ff]:53" 2>/dev/null || true
    }
fi

# 6) Reaplicar rutas ALSA bytcr-rt5640 (SSP0/modem_out -> AIF1 -> Stereo Speaker + HP + DMIC1 IN1P)
if [ -r /proc/asound/card0/id ] && [ "$(cat /proc/asound/card0/id)" = "bytcrrt5640" ]; then
    alsa_amixer -c 0 cset name='media0_out mix 0 media0_in Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='media0_out mix 0 media1_in Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='media0_in Gain 0 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='media0_in Gain 0 Volume' 0,0 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='media1_in Gain 0 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='media1_in Gain 0 Volume' 0,0 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='pcm0_in Gain 0 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='pcm0_in Gain 0 Volume' 0,0 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='modem_out mix 0 pcm0_in Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='modem_out Gain 0 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='modem_out Gain 0 Volume' 0,0 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='modem_in Gain 0 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='modem_in Gain 0 Volume' 0,0 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='DAC MIXL INF1 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='DAC MIXR INF1 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Stereo DAC MIXL DAC L1 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Stereo DAC MIXR DAC R1 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='DAC1 Playback Volume' 175,175 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='SPK MIXL DAC L1 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='SPK MIXR DAC R1 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='SPOL MIX SPKVOL L Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='SPOR MIX SPKVOL R Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Speaker Channel Switch' on,on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Speaker L Playback Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Speaker R Playback Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Speaker Playback Volume' 35,35 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Speaker Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='OUT MIXL DAC L1 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='OUT MIXR DAC R1 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='HPO MIX HPVOL Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='HPO MIX DAC1 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='HP Playback Volume' 31,31 >/dev/null 2>&1
    # Internal digital microphone (DMIC1 on IN1P -> SSP0 modem_in -> pcm1_out)
    alsa_amixer -c 0 cset name='pcm1_out mix 0 modem_in Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='pcm1_out Gain 0 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='pcm1_out Gain 0 Volume' 0,0 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Stereo ADC2 Mux' 0 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Stereo ADC MIXL ADC1 Switch' off >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Stereo ADC MIXR ADC1 Switch' off >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Stereo ADC MIXL ADC2 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Stereo ADC MIXR ADC2 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Mono ADC L2 Mux' 0 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Mono ADC R2 Mux' 0 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Mono ADC MIXL ADC1 Switch' off >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Mono ADC MIXR ADC1 Switch' off >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Mono ADC MIXL ADC2 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Mono ADC MIXR ADC2 Switch' on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='ADC Capture Switch' on,on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='ADC Capture Volume' 85,85 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Mono ADC Capture Switch' on,on >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Mono ADC Capture Volume' 80,80 >/dev/null 2>&1
    alsa_amixer -c 0 cset name='Internal Mic Switch' on >/dev/null 2>&1
fi
