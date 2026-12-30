#!/bin/bash
# One-time setup of Vesper for Fire TV, from a Mac (or Linux). Paste this in Terminal:
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/rusty562/vesper-firetv/main/setup/setup-mac.sh)"
# It installs Vesper if it isn't there yet, switches on its Home button, and gives it the permissions Fire TV has no
# screen for. It changes nothing else on the Fire TV, and nothing on your computer: Google's ADB tool is downloaded to a
# temporary folder and removed at the end. (Windows: setup-windows.ps1. Keep the two the same.)
APK_URL="https://github.com/rusty562/vesper-firetv/releases/latest/download/VesperHome.apk"
PKG=com.vesper.home
SERVICE=$PKG/com.vesper.home.HomeButtonService

stop() { echo; echo "STOPPED: $1"; echo "Fix that, then paste the same line again. Nothing breaks if you run it twice."; exit 1; }

echo; echo "Vesper for Fire TV: one-time setup"; echo
work="$(mktemp -d)" || stop "Couldn't make a temporary folder."
adb="$(command -v adb)"
cleanup() { [ -n "$tv" ] && "$adb" disconnect "$tv" >/dev/null 2>&1; [ -n "$own" ] && "$adb" kill-server >/dev/null 2>&1; rm -rf "$work"; }
trap cleanup EXIT

if [ -z "$adb" ]; then
  echo "Downloading Google's ADB tool..."
  case "$(uname)" in Darwin) os=darwin ;; *) os=linux ;; esac
  curl -fsSL -o "$work/tools.zip" "https://dl.google.com/android/repository/platform-tools-latest-$os.zip" && unzip -q "$work/tools.zip" -d "$work" ||
    stop "Couldn't download the ADB tool. Check this computer's internet connection."
  adb="$work/platform-tools/adb"; own=1
fi

ip="$1"
[ -n "$ip" ] || read -r -p "Type the Fire TV's IP address (like 192.168.1.50), then press Return: " ip
ip="$(printf '%s' "$ip" | tr -d '[:space:]')"; ip="${ip%:5555}"
[[ "$ip" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || stop "\"$ip\" isn't an IP address. It's four numbers with dots, on the TV under My Fire TV > About > Network."
tv="$ip:5555"

echo "Connecting. LOOK AT THE TV: if it asks to allow debugging, tick 'Always allow' and choose OK."
state=
for i in $(seq 1 30); do
  "$adb" connect "$tv" >/dev/null 2>&1
  state="$("$adb" -s "$tv" get-state 2>/dev/null)"
  [ "$state" = device ] && break
  "$adb" -s "$tv" get-state 2>&1 | grep -q unauthorized || { [ "$i" -ge 10 ] && break; }
  sleep 2
done
[ "$state" = device ] || stop "Couldn't connect to the Fire TV. Check that ADB debugging is on, that you chose OK on the TV, that the IP address is right, and that the TV and this computer are on the same Wi-Fi."
sh_tv() { "$adb" -s "$tv" shell "$@" </dev/null | tr -d '\r'; }
sh_tv getprop ro.product.manufacturer | grep -qi '^amazon' || stop "The device at $ip isn't a Fire TV."
# Vesper needs Android 8 (API 26), which Fire TV has from Fire OS 7. No update takes an older Fire TV there.
api="$(sh_tv getprop ro.build.version.sdk)"
if [[ "$api" =~ ^[0-9]+$ ]] && [ "$api" -lt 26 ]; then
  os="$(sh_tv getprop ro.build.version.name | sed 's/ *(.*//')"
  echo; echo "STOPPED: This Fire TV is too old for Vesper. It has ${os:-an older Fire OS}, and Vesper needs Fire OS 7 or newer."
  echo "Nothing was installed or changed. Amazon doesn't offer Fire OS 7 for these models, so Vesper needs a newer Fire TV."
  exit 1
fi

if [ -z "$(sh_tv pm path $PKG)" ]; then
  echo "Downloading and installing Vesper..."
  curl -fsSL -o "$work/Vesper.apk" "$APK_URL" || stop "Couldn't download Vesper. Check this computer's internet connection."
  "$adb" -s "$tv" install -r "$work/Vesper.apk" >/dev/null 2>"$work/err" || stop "The Fire TV refused the app: $(tail -1 "$work/err")"
fi
sh_tv dumpsys package $PKG | grep -q 'android.permission.WRITE_SECURE_SETTINGS' ||
  stop "This Fire TV has the official Vesper, which isn't made for Fire TV. Uninstall it on the TV first (this removes its settings)."

echo "Switching everything on..."
sh_tv pm grant $PKG android.permission.WRITE_SECURE_SETTINGS >/dev/null
sh_tv appops set $PKG GET_USAGE_STATS allow >/dev/null
sh_tv appops set $PKG REQUEST_INSTALL_PACKAGES allow >/dev/null
# Any other accessibility service that's on stays on
now="$(sh_tv settings get secure enabled_accessibility_services)"
case ":$now:" in
  *":$SERVICE:"*) ;;
  ::|:null:) sh_tv settings put secure enabled_accessibility_services $SERVICE ;;
  *) sh_tv settings put secure enabled_accessibility_services "$now:$SERVICE" ;;
esac
sh_tv settings put secure accessibility_enabled 1
sh_tv am start -n $PKG/.HomeActivity >/dev/null 2>&1
sleep 4

# Checked on the TV itself, not assumed
sh_tv dumpsys package $PKG | grep -q 'WRITE_SECURE_SETTINGS: granted=true' || stop "The Fire TV didn't accept the settings permission."
sh_tv dumpsys accessibility | grep -q 'label=Vesper Home button' || stop "The Home button didn't switch on. Restart the Fire TV first."
echo
echo "DONE. Vesper is set up on this Fire TV. Press the Home button on the remote to try it."
echo "Last step: on the TV, turn ADB debugging off again (My Fire TV > Developer options)."
