#!/usr/bin/env bash
# =============================================================================
#  Lenovo Tab M10 3rd Gen (TB328FU) on an Android 12 GSI -> Home Assistant kiosk
#
#  The tablet runs a pure AOSP Android 12 GSI (official, no GMS). No Play Store,
#  no Google services, barely any bloat, so the conversion is lean.
#
#  Display: Kite AOS with the AOSP system WebView, as the only home app; if it
#  crashes, Android restarts it. Connected to Home Assistant over MQTT
#  (brightness, screen on/off, reload, sensors).
#
#  Bring your own Kite AOS build (ARM64) in ./apk/ and a ./kite.env
#  (copy kite.env.example). The MQTT password is entered on the tablet, never stored.
#
#  ./setup.sh             set up (repeatable)
#  ./setup.sh --restore   restore removed apps and the stock launcher
# =============================================================================
set -u

cd "$(dirname "$0")" || exit 1
ROOT=$(pwd)
KITE_APK=$(ls "$ROOT"/apk/kite-aos-*.apk 2>/dev/null | sort | tail -1)
PKG="dev.kite.aos"
HOST_ACT="$PKG/presentation.feature.host.source.host.HostActivity"
ADMIN="$PKG/presentation.core.platform.source.receiver.ApplicationDeviceAdminReceiver"
CONFIG_DEVICE="/sdcard/Download/kite-config.json"
GECKO_CONFIG="/data/local/tmp/$PKG-geckoview-config.yaml"
LAUNCHER="com.android.launcher3"
APPS="$ROOT/removed-apps.txt"
ENV_FILE="$ROOT/kite.env"
LOGDIR="$ROOT/logs"
mkdir -p "$LOGDIR"
LOG="$LOGDIR/setup-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$LOG") 2>&1

# ----------------------------------------------------------------------------- output
if [ -t 1 ] || [ -n "${FORCE_COLOR:-}" ]; then
  B=$'\033[1m'; G=$'\033[32m'; Y=$'\033[33m'; R=$'\033[31m'; C=$'\033[36m'; N=$'\033[0m'
else B=""; G=""; Y=""; R=""; C=""; N=""; fi
step()  { echo; echo "${B}${C}==> $*${N}"; }
info()  { echo "    $*"; }
ok()    { echo "    ${G}OK${N}  $*"; }
warn()  { echo "    ${Y}!!${N}  $*"; }
fail()  { echo; echo "${R}${B}ERROR:${N} $*"; echo "Log: $LOG"; exit 1; }
ask()   { local a; read -r -p "    ${B}?${N}  $* [y/N] " a </dev/tty; case "$a" in y|Y|yes|Yes) return 0;; *) return 1;; esac; }
pause() { read -r -p "    ${B}>${N}  $* – press Enter to continue " _ </dev/tty; }
input() { local a; read -r -p "    ${B}?${N}  $2 [${3}]: " a </dev/tty; printf -v "$1" '%s' "${a:-$3}"; }

wait_until() {
  local desc=$1 timeout=$2; shift 2
  local start=$SECONDS n=0
  printf "    ... %s " "$desc"
  while ! "$@" >/dev/null 2>&1; do
    if [ "$timeout" -gt 0 ] && [ $((SECONDS - start)) -ge "$timeout" ]; then echo " ${Y}(timed out)${N}"; return 1; fi
    n=$((n + 1)); [ $((n % 5)) -eq 0 ] && printf "."
    sleep 2
  done
  echo " ${G}ok${N}"
}

# ----------------------------------------------------------------------------- ADB
adb_state()  { adb devices 2>/dev/null | awk 'NR>1 && NF>=2 {print $2; exit}'; }
adb_ready()  { [ "$(adb_state)" = "device" ]; }
adb_unauth() { [ "$(adb_state)" = "unauthorized" ]; }
adb_count()  { adb devices 2>/dev/null | awk 'NR>1 && NF>=2' | wc -l | tr -d ' '; }
ash()        { adb shell "$@" 2>/dev/null | tr -d '\r'; }
prop()       { ash getprop "$1"; }
pkgs_user0() { ash pm list packages --user 0 | sed 's/^package://'; }
app_list()   { sed 's/#.*//' "$APPS" | awk 'NF {print $1}'; }
kite_version()  { ash dumpsys package "$PKG" | awk -F= '/versionName=/{print $2; exit}'; }
kite_is_home()  { ash cmd package resolve-activity --brief -c android.intent.category.HOME -a android.intent.action.MAIN | grep -q "$PKG/"; }
kite_is_owner() { ash dpm list-owners | grep -q "$PKG"; }
kite_gecko()    { ash dumpsys activity services "$PKG" | grep -q "GeckoChildProcessServices"; }
kite_webview()  { ash dumpsys activity services "$PKG" | grep -q "SandboxedProcessService"; }
boot_done()     { [ "$(prop sys.boot_completed)" = "1" ]; }
json_esc()   { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

# ----------------------------------------------------------------------------- 1. prerequisites
prerequisites() {
  step "1/7  Prerequisites"
  command -v adb >/dev/null 2>&1 || fail "adb is missing (install Android platform-tools)."
  ok "adb: $(adb version | head -1)"
  [ -f "$APPS" ] || fail "removed-apps.txt is missing."
  [ -n "$KITE_APK" ] && [ -f "$KITE_APK" ] || fail "No Kite AOS build found. Put kite-aos-*-arm64.apk into ./apk/."
  ok "Kite AOS: $(basename "$KITE_APK")"
  [ -f "$ENV_FILE" ] || fail "kite.env is missing. Copy kite.env.example to kite.env and fill it in."
  # shellcheck disable=SC1090
  . "$ENV_FILE"
  [ -n "${DASHBOARD_URL:-}" ] && [ -n "${MQTT_HOST:-}" ] || fail "DASHBOARD_URL and MQTT_HOST must be set in kite.env."
  ok "Dashboard: $DASHBOARD_URL · MQTT: ${MQTT_USER:+$MQTT_USER@}$MQTT_HOST:${MQTT_PORT:-1883}"
}

# ----------------------------------------------------------------------------- 2. connect
connect_device() {
  step "2/7  Connect the tablet"
  if ! adb_ready; then
    info "On the tablet: Settings -> About tablet -> tap 'Build number' 7x,"
    info "then System -> Developer options -> enable 'USB debugging', confirm on the device."
    printf "    ... waiting for the tablet "
    local warned=0
    while ! adb_ready; do
      if adb_unauth && [ $warned -eq 0 ]; then echo; warn "Tablet found but not authorized – confirm on the device"; printf "    ... "; warned=1; fi
      printf "."; sleep 2
    done
    echo " ${G}ok${N}"
  fi
  [ "$(adb_count)" = "1" ] || fail "More than one Android device connected. Connect only the tablet."
  export ANDROID_SERIAL; ANDROID_SERIAL=$(adb get-serialno | tr -d '\r')

  local rel abi
  rel=$(prop ro.build.version.release); abi=$(prop ro.product.cpu.abi)
  info "Serial: $ANDROID_SERIAL"
  info "Android $rel / $abi / $(prop ro.build.flavor)"
  ash getprop > "$LOGDIR/$ANDROID_SERIAL-getprop-$(date +%Y%m%d-%H%M%S).txt"
  [ "$rel" = "12" ]        || { warn "This is not Android 12 ($rel)."; ask "Continue anyway?" || exit 1; }
  case "$abi" in arm64*) ;; *) warn "Not an arm64 ABI ($abi)."; ask "Continue anyway?" || exit 1 ;; esac

  local lvl; lvl=$(ash dumpsys battery | awk '/level:/{print $2; exit}')
  [ -n "$lvl" ] && [ "$lvl" -lt 30 ] && warn "Battery only at $lvl % – keep it on the charger."
}

# ----------------------------------------------------------------------------- 3. remove apps
remove_apps() {
  step "3/7  Remove unnecessary AOSP apps"
  local have p removed=0 failed=0 res
  have=$(pkgs_user0)
  for p in $(app_list); do
    echo "$have" | grep -qx "$p" || continue
    res=$(ash pm uninstall -k --user 0 "$p")
    if [ "$res" = "Success" ]; then removed=$((removed + 1)); info "removed: $p"
    else failed=$((failed + 1)); warn "$p: $res"; fi
  done
  if [ "$failed" -gt 0 ]; then warn "Apps: $removed removed, $failed not possible"
  else ok "Apps: $removed removed"; fi
}

check_system() {
  local t crash
  t=$(ash date +"%m-%d %H:%M:%S.000")
  ash am start -W -n com.android.settings/.Settings >/dev/null
  sleep 4
  crash=$(adb logcat -b crash -d -T "$t" 2>/dev/null | grep -A2 "Process: com.android.settings" | grep -m1 -E "Exception|Error" | sed 's/^.*: //')
  ash am force-stop com.android.settings
  if [ -n "$crash" ]; then warn "Settings app crashes: $crash (./setup.sh --restore brings everything back)."
  else ok "Settings app starts"; fi
  if ash cmd wifi status | grep -q -i "is connected to"; then ok "Wi-Fi connected"
  else warn "Wi-Fi not connected – check on the tablet"; fi
}

restore_apps() {
  step "Restore removed apps and the stock launcher"
  local p res
  for p in $(app_list); do
    res=$(ash cmd package install-existing --user 0 "$p")
    case "$res" in *installed*) info "restored: $p";; *) warn "$p: $res";; esac
  done
  ash cmd package install-existing --user 0 "$LAUNCHER" >/dev/null
  ash cmd role remove-role-holder --user 0 android.app.role.HOME "$PKG" >/dev/null
  ash am clear-debug-app
  ash rm -f "$GECKO_CONFIG"
  ash settings put global hide_error_dialogs 0
  ok "Done – the AOSP launcher is the home app again."
}

# ----------------------------------------------------------------------------- 4. install Kite
install_kite() {
  step "4/7  Install Kite AOS"
  local want cur out
  want=$(basename "$KITE_APK" | sed -E 's/^kite-aos-(.*)-arm64\.apk$/\1/')
  cur=$(kite_version)
  if [ "$cur" = "$want" ]; then ok "Kite AOS $want is installed"; return 0; fi
  ash settings put global verifier_verify_adb_installs 0
  info "Installing ${cur:+(replacing $cur) }..."
  out=$(adb install -r -g "$KITE_APK" 2>&1); echo "$out" | tail -1 | sed 's/^/      /'
  if echo "$out" | grep -q "INSTALL_FAILED_UPDATE_INCOMPATIBLE"; then
    kite_is_owner && fail "Kite $cur is device owner – factory reset the tablet."
    warn "Kite $cur is signed differently and will be removed (Kite settings are lost)."
    ash pm uninstall "$PKG" >/dev/null
    adb install -r -g "$KITE_APK" || fail "Installing Kite AOS failed."
  elif ! echo "$out" | grep -q "^Success"; then
    fail "Installing Kite AOS failed."
  fi
  ok "Kite AOS $(kite_version) installed"
}

# ----------------------------------------------------------------------------- 5. configure system
configure_system() {
  step "5/7  Configure the system"
  ash settings put global stay_on_while_plugged_in 7
  ash settings put system screen_off_timeout 2147483647
  ash settings put system screen_brightness_mode 0
  ash settings put secure screensaver_enabled 0
  ash settings put secure screensaver_activate_on_dock 0
  ash settings put secure screensaver_activate_on_sleep 0
  ash locksettings set-disabled true >/dev/null
  ash settings put global heads_up_notifications_enabled 0
  ash settings put global window_animation_scale 0
  ash settings put global transition_animation_scale 0
  ash settings put global animator_duration_scale 0
  ash settings put global low_power 0
  ash cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural >/dev/null
  ok "Screen stays on, no lock, no banners, gesture navigation"

  local p
  for p in CAMERA RECORD_AUDIO POST_NOTIFICATIONS; do ash pm grant "$PKG" "android.permission.$p" >/dev/null; done
  ash appops set "$PKG" SYSTEM_ALERT_WINDOW allow
  ash appops set "$PKG" WRITE_SETTINGS allow
  ash appops set "$PKG" SCHEDULE_EXACT_ALARM allow
  ash appops set "$PKG" RUN_ANY_IN_BACKGROUND allow
  ash appops set "$PKG" RUN_IN_BACKGROUND allow
  ash dumpsys deviceidle whitelist +"$PKG" >/dev/null
  ash am set-standby-bucket "$PKG" active
  ash dpm set-active-admin --user 0 "$ADMIN" >/dev/null
  ok "Kite: permissions, device admin, no battery optimization"

  ash cmd role add-role-holder --user 0 android.app.role.HOME "$PKG" >/dev/null
  kite_is_home || ash cmd package set-home-activity --user 0 "$HOST_ACT" >/dev/null
  if kite_is_home; then
    ok "Kite is the home app"
    if pkgs_user0 | grep -qx "$LAUNCHER"; then
      ash pm uninstall -k --user 0 "$LAUNCHER" >/dev/null && ok "AOSP launcher removed (Kite restarts after a crash)"
    fi
  else
    warn "Could not set Kite as the home app – the AOSP launcher stays"
  fi
  ash settings put global show_first_crash_dialog 0
  ash settings put global hide_error_dialogs 1
  ash am clear-debug-app
  ash rm -f "$GECKO_CONFIG"
}

# ----------------------------------------------------------------------------- 6. set up Kite
setup_kite() {
  step "6/7  Set up Kite"
  local tail client
  tail=$(printf '%s' "$ANDROID_SERIAL" | tail -c 4)
  input DISPLAY_NAME "Name of this display in Home Assistant" "Wall display $tail"
  DISPLAY_NAME=$(printf '%s' "$DISPLAY_NAME" | LC_ALL=C tr -cd 'A-Za-z0-9_. -' | cut -c1-64)
  info "Name in Kite/Home Assistant: $DISPLAY_NAME"
  client="kite-$(printf '%s' "$ANDROID_SERIAL" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9')"

  local cfg="$LOGDIR/$ANDROID_SERIAL-kite-config.json"
  cat > "$cfg" <<JSON
{
  "dashboardUrl": "$(json_esc "$DASHBOARD_URL")",
  "whitelistUrl": "http://",
  "trustAllSsl": false,
  "theme": "Dark",
  "dockPosition": "Left",
  "isAutoReturnEnabled": true,
  "webEngine": "AndroidWebView",
  "mqttIp": "$(json_esc "$MQTT_HOST")",
  "mqttPort": "$(json_esc "${MQTT_PORT:-1883}")",
  "mqttClientId": "$client",
  "mqttUsername": "$(json_esc "${MQTT_USER:-}")",
  "mqttFriendlyName": "$(json_esc "$DISPLAY_NAME")",
  "isMqttEnabled": true,
  "isMotionEnabled": false
}
JSON
  adb push "$cfg" "$CONFIG_DEVICE" >/dev/null || fail "Could not copy the config to the tablet."
  ok "Config is on the tablet: Download/kite-config.json (MQTT client: $client)"

  ash am start -n "$HOST_ACT" >/dev/null
  info "On the tablet:"
  info "  1. Setup wizard: permissions are already granted -> Next; dashboard URL: $DASHBOARD_URL -> Done"
  info "  2. Settings (button at the edge) -> Import configuration -> Download/kite-config.json"
  info "  3. Settings -> MQTT: enter the password"
  info "  4. Settings -> Resilience: enable 'Scheduled reload', hour 3"
  info "  5. In the dashboard, sign in to Home Assistant with the wall-display user"
  pause "When everything is done"

  ash am force-stop com.android.settings
  ash am force-stop "$PKG"; sleep 2; ash am start -n "$HOST_ACT" >/dev/null
  if wait_until "waiting for the WebView" 60 kite_webview; then
    ok "Dashboard runs with the system WebView"
  else
    warn "WebView renderer not detected – check Kite -> Settings -> Web kiosk -> Browser Engine"
    kite_gecko && warn "GeckoView is running – set the engine in Kite to 'Android WebView'"
  fi
  ash rm -f "$CONFIG_DEVICE"
}

# ----------------------------------------------------------------------------- 7. reboot test
reboot_check() {
  step "7/7  Reboot test"
  info "Tablet reboots ..."
  adb reboot
  sleep 5
  wait_until "waiting for the tablet" 120 adb_ready || fail "Tablet does not report back over adb after the reboot."
  if ! wait_until "waiting for the system to start" 180 boot_done; then
    warn "System does not finish booting – crash in the system process:"
    adb logcat -d -b crash 2>/dev/null | grep -A4 "FATAL EXCEPTION IN SYSTEM PROCESS" | tail -10 | sed 's/^/      /'
    fail "Tablet hangs at boot – likely one removed package too many (removed-apps.txt). ./setup.sh --restore, or reflash the GSI."
  fi
  ok "System started"
  if wait_until "waiting for Kite with WebView" 90 kite_webview; then ok "Kite runs after the reboot"
  else warn "Kite does not run after the reboot – check on the tablet"; fi
}

# ----------------------------------------------------------------------------- main
echo "${B}Lenovo TB328FU (A12 GSI) -> Home Assistant wall panel (Kite AOS)${N}   (Log: $LOG)"
if [ "${1:-}" = "--restore" ]; then
  command -v adb >/dev/null 2>&1 || fail "adb is missing."
  connect_device; restore_apps; exit 0
fi
prerequisites
connect_device
remove_apps
check_system
install_kite
configure_system
setup_kite
reboot_check
step "Done"
ok "Tablet $ANDROID_SERIAL is set up."
info "In Home Assistant '$DISPLAY_NAME' appears over MQTT discovery:"
info "  brightness, volume, screen on/off, reload, home, clear cache, URL, sensors."
