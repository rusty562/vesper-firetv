# One-time setup of Vesper for Fire TV, from Windows 10 or 11. Paste this in PowerShell:
#   irm https://raw.githubusercontent.com/rusty562/vesper-firetv/main/setup/setup-windows.ps1 | iex
# It installs Vesper if it isn't there yet, switches on its Home button, and gives it the permissions Fire TV has no
# screen for. It changes nothing else on the Fire TV, and nothing on your computer: Google's ADB tool is downloaded to a
# temporary folder and removed at the end. (Mac: setup-mac.sh. Keep the two the same.)
& {
  $ProgressPreference = 'SilentlyContinue'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  $apkUrl = 'https://github.com/rusty562/vesper-firetv/releases/latest/download/VesperHome.apk'
  $pkg = 'com.vesper.home'
  $service = "$pkg/com.vesper.home.HomeButtonService"
  $work = Join-Path ([IO.Path]::GetTempPath()) ('vesper-' + [Guid]::NewGuid().ToString('N'))
  $adb = Join-Path $work 'platform-tools\adb.exe'
  $tv = $null

  # adb's own messages mustn't stop the script: every result is checked below instead
  function Adb { $ErrorActionPreference = 'Continue'; (& $adb @args 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -ne 'System.Management.Automation.RemoteException' }) -join "`n" }
  function Tv([string]$command) { (Adb -s $tv shell $command).Trim() }

  try {
    Write-Host "`nVesper for Fire TV: one-time setup`n"
    New-Item -ItemType Directory -Path $work | Out-Null
    Write-Host "Downloading Google's ADB tool..."
    try {
      Invoke-WebRequest -UseBasicParsing 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip' -OutFile "$work\tools.zip" -ErrorAction Stop
      Expand-Archive "$work\tools.zip" $work -ErrorAction Stop
    } catch { throw "Couldn't download the ADB tool. Check this computer's internet connection." }

    $ip = ((Read-Host "Type the Fire TV's IP address (like 192.168.1.50), then press Enter") -replace '\s', '') -replace ':5555$', ''
    if ($ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { throw "`"$ip`" isn't an IP address. It's four numbers with dots, on the TV under My Fire TV > About > Network." }
    $tv = "${ip}:5555"

    Write-Host "Connecting. LOOK AT THE TV: if it asks to allow debugging, tick 'Always allow' and choose OK."
    $state = ''
    for ($i = 1; $i -le 30; $i++) {
      Adb connect $tv | Out-Null
      $state = (Adb -s $tv get-state).Trim()
      if ($state -match '(?m)^device$') { break }
      if ($state -notmatch 'unauthorized' -and $i -ge 10) { break }
      Start-Sleep 2
    }
    if ($state -notmatch '(?m)^device$') { throw "Couldn't connect to the Fire TV. Check that ADB debugging is on, that you chose OK on the TV, that the IP address is right, and that the TV and this computer are on the same Wi-Fi." }
    if ((Tv 'getprop ro.product.manufacturer') -notmatch '(?i)^amazon') { throw "The device at $ip isn't a Fire TV." }
    # Vesper needs Android 8 (API 26), which Fire TV has from Fire OS 7. No update takes an older Fire TV there.
    $api = Tv 'getprop ro.build.version.sdk'
    if ($api -match '^\d+$' -and [int]$api -lt 26) {
      $os = (Tv 'getprop ro.build.version.name') -replace '\s*\(.*$', ''
      Write-Host "`nSTOPPED: This Fire TV is too old for Vesper. It has $(if ($os) { $os } else { 'an older Fire OS' }), and Vesper needs Fire OS 7 or newer." -ForegroundColor Yellow
      Write-Host "Nothing was installed or changed. Amazon doesn't offer Fire OS 7 for these models, so Vesper needs a newer Fire TV."
      return
    }

    if ((Tv "pm path $pkg") -notmatch 'package:') {
      Write-Host 'Downloading and installing Vesper...'
      try { Invoke-WebRequest -UseBasicParsing $apkUrl -OutFile "$work\Vesper.apk" -ErrorAction Stop }
      catch { throw "Couldn't download Vesper. Check this computer's internet connection." }
      $result = Adb -s $tv install -r "$work\Vesper.apk"
      if ($result -notmatch 'Success') { throw "The Fire TV refused the app: $result" }
    }
    if ((Tv "dumpsys package $pkg") -notmatch 'android\.permission\.WRITE_SECURE_SETTINGS') {
      throw "This Fire TV has the official Vesper, which isn't made for Fire TV. Uninstall it on the TV first (this removes its settings)."
    }

    Write-Host 'Switching everything on...'
    Tv "pm grant $pkg android.permission.WRITE_SECURE_SETTINGS" | Out-Null
    Tv "appops set $pkg GET_USAGE_STATS allow" | Out-Null
    Tv "appops set $pkg REQUEST_INSTALL_PACKAGES allow" | Out-Null
    # Any other accessibility service that's on stays on
    $now = Tv 'settings get secure enabled_accessibility_services'
    if (-not (":${now}:").Contains(":${service}:")) {
      $all = if ($now -eq '' -or $now -eq 'null') { $service } else { "${now}:$service" }
      Tv "settings put secure enabled_accessibility_services $all" | Out-Null
    }
    Tv 'settings put secure accessibility_enabled 1' | Out-Null
    Tv "am start -n $pkg/.HomeActivity" | Out-Null
    Start-Sleep 4

    # Checked on the TV itself, not assumed
    if ((Tv "dumpsys package $pkg") -notmatch 'WRITE_SECURE_SETTINGS: granted=true') { throw "The Fire TV didn't accept the settings permission." }
    if ((Tv 'dumpsys accessibility') -notmatch 'label=Vesper Home button') { throw "The Home button didn't switch on. Restart the Fire TV first." }
    Write-Host "`nDONE. Vesper is set up on this Fire TV. Press the Home button on the remote to try it." -ForegroundColor Green
    Write-Host 'Last step: on the TV, turn ADB debugging off again (My Fire TV > Developer options).'
  } catch {
    Write-Host "`nSTOPPED: $($_.Exception.Message)" -ForegroundColor Yellow
    Write-Host 'Fix that, then paste the same line again. Nothing breaks if you run it twice.'
  } finally {
    if (Test-Path $adb) { if ($tv) { Adb disconnect $tv | Out-Null }; Adb kill-server | Out-Null }
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
  }
}
