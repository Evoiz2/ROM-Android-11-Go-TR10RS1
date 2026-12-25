# TR10RS1 Bay Trail hardware hooks for Android-x86 11 Go 32-bit (/system/etc/init.sh)
# Sourced automatically by /system/etc/init.sh via hw_sh=/vendor/etc/init.sh

function setup_tr10rs1_audio()
{
    local c cid
    for c in $(grep '\[.*\]' /proc/asound/cards 2>/dev/null | awk '{print $1}'); do
        cid=$(cat /proc/asound/card$c/id 2>/dev/null)
        if [ "$cid" = "bytcrrt5640" ]; then
            # 1) Intel Bay Trail SST DSP mixer (TR10RS1 hardware routing: SSP0/modem_out -> RT5640 AIF1)
            alsa_amixer -c $c cset name='media0_out mix 0 media0_in Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='media0_out mix 0 media1_in Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='media0_in Gain 0 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='media0_in Gain 0 Volume' 0,0 >/dev/null 2>&1
            alsa_amixer -c $c cset name='media1_in Gain 0 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='media1_in Gain 0 Volume' 0,0 >/dev/null 2>&1
            alsa_amixer -c $c cset name='pcm0_in Gain 0 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='pcm0_in Gain 0 Volume' 0,0 >/dev/null 2>&1
            alsa_amixer -c $c cset name='modem_out mix 0 pcm0_in Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='modem_out Gain 0 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='modem_out Gain 0 Volume' 0,0 >/dev/null 2>&1
            alsa_amixer -c $c cset name='modem_in Gain 0 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='modem_in Gain 0 Volume' 0,0 >/dev/null 2>&1

            # 2) Realtek RT5640 AIF1 (INF1 -> DAC1 -> Stereo DAC)
            alsa_amixer -c $c cset name='DAC MIXL INF1 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='DAC MIXR INF1 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='Stereo DAC MIXL DAC L1 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='Stereo DAC MIXR DAC R1 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='DAC1 Playback Volume' 175,175 >/dev/null 2>&1

            # 3) Stereo Speaker output
            alsa_amixer -c $c cset name='SPK MIXL DAC L1 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='SPK MIXR DAC R1 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='SPOL MIX SPKVOL L Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='SPOR MIX SPKVOL R Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='Speaker Channel Switch' on,on >/dev/null 2>&1
            alsa_amixer -c $c cset name='Speaker L Playback Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='Speaker R Playback Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='Speaker Playback Volume' 35,35 >/dev/null 2>&1
            alsa_amixer -c $c cset name='Speaker Switch' on >/dev/null 2>&1

            # 4) Headphone path prepared
            alsa_amixer -c $c cset name='OUT MIXL DAC L1 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='OUT MIXR DAC R1 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='HPO MIX HPVOL Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='HPO MIX DAC1 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='HP Playback Volume' 31,31 >/dev/null 2>&1

            # 5) Internal digital microphone (DMIC1 on IN1P -> SSP0 modem_in -> pcm1_out)
            alsa_amixer -c $c cset name='pcm1_out mix 0 modem_in Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='pcm1_out Gain 0 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='pcm1_out Gain 0 Volume' 0,0 >/dev/null 2>&1
            alsa_amixer -c $c cset name='Stereo ADC2 Mux' 0 >/dev/null 2>&1
            alsa_amixer -c $c cset name='Stereo ADC MIXL ADC1 Switch' off >/dev/null 2>&1
            alsa_amixer -c $c cset name='Stereo ADC MIXR ADC1 Switch' off >/dev/null 2>&1
            alsa_amixer -c $c cset name='Stereo ADC MIXL ADC2 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='Stereo ADC MIXR ADC2 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='Mono ADC L2 Mux' 0 >/dev/null 2>&1
            alsa_amixer -c $c cset name='Mono ADC R2 Mux' 0 >/dev/null 2>&1
            alsa_amixer -c $c cset name='Mono ADC MIXL ADC1 Switch' off >/dev/null 2>&1
            alsa_amixer -c $c cset name='Mono ADC MIXR ADC1 Switch' off >/dev/null 2>&1
            alsa_amixer -c $c cset name='Mono ADC MIXL ADC2 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='Mono ADC MIXR ADC2 Switch' on >/dev/null 2>&1
            alsa_amixer -c $c cset name='ADC Capture Switch' on,on >/dev/null 2>&1
            alsa_amixer -c $c cset name='ADC Capture Volume' 85,85 >/dev/null 2>&1
            alsa_amixer -c $c cset name='Mono ADC Capture Switch' on,on >/dev/null 2>&1
            alsa_amixer -c $c cset name='Mono ADC Capture Volume' 80,80 >/dev/null 2>&1
            alsa_amixer -c $c cset name='Internal Mic Switch' on >/dev/null 2>&1
        fi
    done
}

function init_misc()
{
    setprop ro.product.manufacturer "ECS"
    setprop ro.product.model "TR10RS1"
    [ -d /sys/devices/system/cpu/cpu0/cpufreq ] || modprobe acpi-cpufreq
    echo y > /sys/kernel/mm/lru_gen/enabled 2>/dev/null || true
    echo 1000 > /sys/kernel/mm/lru_gen/min_ttl_ms 2>/dev/null || true
}

function set_lowmem()
{
    # Android 11 Go en 1 GB RAM: usar modo low_ram nativo + PSI LMKD (no minfree legacy)
    setprop ro.config.low_ram true
    setprop ro.lmk.use_psi true
    setprop ro.lmk.use_minfree_levels false
}

function init_hal_bluetooth()
{
    local r
    for r in /sys/class/rfkill/*; do
        [ -e "$r/type" ] || continue
        local t
        t=$(cat "$r/type" 2>/dev/null)
        [ "$t" = "wlan" -o "$t" = "bluetooth" ] && echo 1 > "$r/state"
    done
    # OBDA8723:00 (RTL8723BS BT) es gestionado nativamente por el kernel hci_h5 serdev
    # con /lib/firmware/rtl_bt/rtl8723bs_fw.bin + rtl8723bs_config-OBDA8723.bin.
    # NO lanzar rtk_hciattach sobre la misma UART; arrancar el HAL Bluetooth de Android 11.
    start vendor.bluetooth-1-1 2>/dev/null || true
    start vendor.bluetooth-1-0 2>/dev/null || true
}

function init_hal_camera()
{
    set_prop_if_empty hal.camera.0 0,0
    set_prop_if_empty hal.camera.1 1,0
}

function init_hal_thermal()
{
    # Control térmico gestionado por el hardware Intel Atom Z3735F sin thermal-daemon en RAM
    setprop vendor.thermal.enable 0
}

function init_ril()
{
    # Tablet solo Wi-Fi sin módem celular
    return 0
}

function post_init()
{
    setprop ro.product.manufacturer "ECS"
    setprop ro.product.model "TR10RS1"
    setprop app.setupwizard.disable 1
    set_property config.override_forced_orient true
    set_property sleep.state mem

    # Vincular controlador USB OTG UDC para ConfigFS/FunctionFS ADB+MTP
    local udc
    udc=$(ls /sys/class/udc 2>/dev/null | head -n1)
    [ -n "$udc" ] && setprop sys.usb.controller "$udc"

    # Cargar módulos Wi-Fi, Audio (DMI auto-selecciona SSP0->AIF1 25MHz + jack SUS GPIO 27) y BT
    modprobe r8723bs 2>/dev/null || true
    modprobe snd-soc-sst-bytcr-rt5640 2>/dev/null || true
    modprobe hci_uart 2>/dev/null || true

    setup_tr10rs1_audio

    # Permisos de retroiluminación Intel LPSS PWM0
    for b in /sys/class/backlight/*/brightness; do
        [ -e "$b" ] && chown 1000.1000 "$b" && chmod 0664 "$b"
    done
}

function do_bootcomplete()
{
    setprop app.setupwizard.disable 1
    setup_tr10rs1_audio
    iw dev wlan0 set power_save off 2>/dev/null || true
    if [ ! -f /data/misc/wifi/wpa_supplicant.conf ] && [ -f /system/etc/wifi/wpa_supplicant.conf ]; then
        cp -a /system/etc/wifi/wpa_supplicant.conf /data/misc/wifi/wpa_supplicant.conf
        chown 1010.1010 /data/misc/wifi/wpa_supplicant.conf
        chmod 660 /data/misc/wifi/wpa_supplicant.conf
    fi
}
