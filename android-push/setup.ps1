$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$build = Join-Path $root 'Tankobattler/android/build'
$gradle = Join-Path $build 'build.gradle'
if (!(Test-Path $gradle)) {
    throw 'Install Android Build Template in the Godot Project menu first.'
}
$manifest = Join-Path $build 'src/main/AndroidManifest.xml'
if (!(Test-Path $manifest)) { $manifest = Join-Path $build 'AndroidManifest.xml' }
if (!(Test-Path $manifest)) { throw 'Android template manifest not found.' }
$config = Get-Content (Join-Path $PSScriptRoot 'google-services.json') -Raw | ConvertFrom-Json
$package = 'com.krasavingg.tankobattler'
$client = @($config.client | Where-Object { $_.client_info.android_client_info.package_name -eq $package })
if ($client.Count -ne 1) { throw 'Firebase package does not match the Android export.' }
$client = $client[0]
$java = Join-Path $build 'tank_push/java/com/krasavingg/tankobattler/push'
$res = Join-Path $build 'tank_push/res/values'
New-Item $java,$res -ItemType Directory -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot 'TankPush.java') $java -Force
Copy-Item (Join-Path $PSScriptRoot 'TankMessaging.java') $java -Force
Copy-Item (Join-Path $PSScriptRoot 'PushOpenActivity.java') $java -Force
$utf8 = New-Object System.Text.UTF8Encoding($false)
$values = [ordered]@{
  google_app_id = $client.client_info.mobilesdk_app_id
  google_api_key = $client.api_key[0].current_key
  gcm_defaultSenderId = $config.project_info.project_number
  project_id = $config.project_info.project_id
  google_storage_bucket = $config.project_info.storage_bucket
}
$xml = '<?xml version="1.0" encoding="utf-8"?><resources>'
foreach ($key in $values.Keys) {
  if ($values[$key]) {
    $escaped = [System.Security.SecurityElement]::Escape([string]$values[$key])
    $xml += '<string name="' + $key + '" translatable="false">' + $escaped + '</string>'
  }
}
$xml += '</resources>'
[IO.File]::WriteAllText((Join-Path $res 'firebase_values.xml'), $xml, $utf8)
$g = [IO.File]::ReadAllText($gradle)
if (!$g.Contains('// TANKOBATTLER_FIREBASE_BEGIN')) {
    $g += @'

// TANKOBATTLER_FIREBASE_BEGIN
dependencies {
    implementation 'com.google.firebase:firebase-messaging:24.1.2'
}
android {
    sourceSets {
        main {
            java.srcDir 'tank_push/java'
            res.srcDir 'tank_push/res'
        }
    }
}
// TANKOBATTLER_FIREBASE_END
'@
    [IO.File]::WriteAllText($gradle, $g, $utf8)
}
[xml]$doc = Get-Content $manifest -Raw
$ns = 'http://schemas.android.com/apk/res/android'
$app = $doc.manifest.application
if (!$app) { throw 'Application node not found in Android template.' }
function Add-AndroidElement($parent, [string]$type, [string]$name, [hashtable]$attrs) {
    $node = @($parent.ChildNodes | Where-Object { $_.Name -eq $type -and $_.GetAttribute('name',$ns) -eq $name }) | Select-Object -First 1
    if (!$node) {
        $node = $doc.CreateElement($type)
        [void]$node.SetAttribute('name',$ns,$name)
        $parent.AppendChild($node) | Out-Null
    }
    foreach ($key in $attrs.Keys) { [void]$node.SetAttribute($key,$ns,[string]$attrs[$key]) }
    return ,$node
}
Add-AndroidElement $doc.manifest 'uses-permission' 'android.permission.POST_NOTIFICATIONS' @{} | Out-Null
Add-AndroidElement $app 'meta-data' 'org.godotengine.plugin.v2.TankPush' @{value='com.krasavingg.tankobattler.push.TankPush'} | Out-Null
Add-AndroidElement $app 'meta-data' 'com.google.firebase.messaging.default_notification_channel_id' @{value='tankobattler'} | Out-Null
$service = Add-AndroidElement $app 'service' 'com.krasavingg.tankobattler.push.TankMessaging' @{exported='false'}
if (!$service.SelectSingleNode('intent-filter')) {
  $filter = $doc.CreateElement('intent-filter')
  Add-AndroidElement $filter 'action' 'com.google.firebase.MESSAGING_EVENT' @{} | Out-Null
  $service.AppendChild($filter) | Out-Null
}
$activity = Add-AndroidElement $app 'activity' 'com.krasavingg.tankobattler.push.PushOpenActivity' @{exported='false';theme='@android:style/Theme.NoDisplay';noHistory='true'}
if (!$activity.SelectSingleNode('intent-filter')) {
  $filter = $doc.CreateElement('intent-filter')
  Add-AndroidElement $filter 'action' 'com.krasavingg.tankobattler.OPEN_NOTICE' @{} | Out-Null
  Add-AndroidElement $filter 'category' 'android.intent.category.DEFAULT' @{} | Out-Null
  $activity.AppendChild($filter) | Out-Null
}
$doc.Save($manifest)
# The standard non-Gradle export silently omits this custom bridge. Enable the
# existing Android preset only; never change package, version or signing keys.
$preset = Join-Path $root 'Tankobattler/export_presets.cfg'
if (!(Test-Path $preset)) { throw 'Create the Android export preset in Godot first.' }
$cfg = [IO.File]::ReadAllText($preset)
if (!$cfg.Contains('gradle_build/use_gradle_build=')) { throw 'Android export preset not found.' }
$cfg = [regex]::Replace($cfg, '(?m)^gradle_build/use_gradle_build\s*=\s*(true|false)\s*$', 'gradle_build/use_gradle_build=true')
$cfg = [regex]::Replace($cfg, '(?m)^permissions/post_notifications\s*=\s*(true|false)\s*$', 'permissions/post_notifications=true')
[IO.File]::WriteAllText($preset, $cfg, $utf8)
Write-Host 'Firebase configured. Gradle export enabled. Keep the EXISTING package/signing key; restart Godot if the export dialog was open.' 

