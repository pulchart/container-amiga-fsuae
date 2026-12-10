#!/bin/sh
# boot-test: boots AMIGA_SYSTEM in the emulator of the image, formats and fills
# a disk with an RDB, answers a requester and takes a screenshot
set -eu
w=$(mktemp -d)
mkdir -p "$w/out" "$w/home"
case $AMIGA_SYSTEM in
*/amigaos3.1) kick=40 ;;
*/amigaos3.2.3) kick=47 ;;
*) kick=51 ;;
esac
ctl=${AMIGA_HD_CONTROLLER:-ide0}

rdbtool "$w/disk.hdf" create size=16M + init + add size=100% name=TST0 dostype=DOS3 >/dev/null
printf '%s\n' 'FailAt 1000' 'MakeDir RAM:T RAM:ENV' 'Assign >NIL: ENV: RAM:ENV' 'Assign >NIL: T: RAM:T' \
    'Echo "" >RAM:enter' 'Version >OUT:version.txt' 'CPU >OUT:cpu.txt' \
    'SYS:System/Format DRIVE TST0: NAME Test QUICK NOICONS <RAM:enter >NIL:' \
    'MakeDir TST0:c' 'Copy C: TST0:c QUIET' 'Delete TST0:c/List QUIET' 'Wait 1' \
    'C:List TST0:c FILES LFORMAT "%n" >OUT:list.txt' \
    'RequestChoice >OUT:choice.txt TITLE "Test" BODY "Answer" GADGETS "Yes|No"' 'Echo "DONE" >OUT:done' \
    >"$AMIGA_SYSTEM/S/Startup-Sequence"

if command -v fs-uae >/dev/null; then
    {
        printf '%s\n' "[fs-uae]" "amiga_model = A1200" "cpu = 68040-NOMMU" "chip_memory = 2048" "fast_memory = 8192" \
            "kickstart_file = $AMIGA_KICKSTART"
        [ -z "${AMIGA_KICKSTART_EXT:-}" ] || echo "kickstart_ext_file = $AMIGA_KICKSTART_EXT"
        printf '%s\n' "hard_drive_0 = $w/out" "hard_drive_0_label = OUT" "hard_drive_0_priority = -128" \
            "hard_drive_1 = $w/disk.hdf" "hard_drive_1_type = rdb" "hard_drive_1_controller = $ctl" \
            "hard_drive_2 = $AMIGA_SYSTEM" "hard_drive_2_label = Boot" "hard_drive_2_priority = 10" \
            "joystick_port_1 = none" "uae_cpu_speed = max" "base_dir = $w/home"
    } >"$w/run.fs-uae"
    run="fs-uae $w/run.fs-uae"
else
    {
        printf '%s\n' "use_gui=no" "chipset=aga" "chipset_compatible=A1200" "cpu_model=68040" "fpu_model=68040" \
            "cpu_24bit_addressing=false" "cpu_speed=max" "cpu_compatible=false" "chipmem_size=4" "fastmem_size=8" \
            "kickstart_rom_file=$AMIGA_KICKSTART"
        [ -z "${AMIGA_KICKSTART_EXT:-}" ] || echo "kickstart_ext_rom_file=$AMIGA_KICKSTART_EXT"
        printf '%s\n' "nr_floppies=0" "floppy0type=-1" "joyport1=none" \
            "filesystem2=rw,OUT:OUT:$w/out,-128" "hardfile2=rw,DH1:$w/disk.hdf,0,0,0,512,0,,$ctl" \
            "filesystem2=rw,Boot:Boot:$AMIGA_SYSTEM,10"
    } >"$w/run.uae"
    run="env HOME=$w/home WINUAE_INI=$w/home/winuae.ini winuae -f $w/run.uae"
fi

# shellcheck disable=SC2016
printf '%s\n' "$run"' >"$1/emulator.log" 2>&1 &' \
    'for _ in $(seq 120); do [ -e "$1/out/done" ] && break; xdotool key super+v; sleep 1; done' \
    'python3 -c "from PIL import ImageGrab; ImageGrab.grab(xdisplay=\"\").save(\"$1/screen.png\")"' \
    'kill -TERM $!; wait $!' >"$w/run.sh"
xvfb-run -a sh "$w/run.sh" "$w"

fail() {
    echo "$1" >&2
    exit 1
}
grep -q "Kickstart $kick\." "$w/out/version.txt" 2>/dev/null || {
    cat "$w/emulator.log" >&2
    fail "$AMIGA_SYSTEM did not boot or did not report Kickstart $kick"
}
tr '\r' '\n' <"$w/out/version.txt"
cat "$w/out/cpu.txt" 2>/dev/null || true
{ grep -qx Copy "$w/out/list.txt" && ! grep -qx List "$w/out/list.txt"; } ||
    fail "Format, MakeDir, Copy, Delete or List failed on the RDB disk"
grep -q 1 "$w/out/choice.txt" || fail "xdotool did not answer the requester"
[ -s "$w/screen.png" ] || fail "Pillow took no screenshot"
