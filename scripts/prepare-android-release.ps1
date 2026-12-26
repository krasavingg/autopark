param(
  [Parameter(Mandatory=$true)][ValidateSet('apk','aab')][string]$Format,
  [Parameter(Mandatory=$true)][ValidateRange(1,2100000000)][int]$VersionCode,
  [string]$PresetName='Android',
  [ValidatePattern('^\d+\.\d+\.\d+$')][string]$VersionName='0.6.3'
)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$cfgPath=Join-Path $root 'Tankobattler/export_presets.cfg'
if (!(Test-Path $cfgPath)) { throw 'Create the Android export preset in Godot first.' }
$cfg=[IO.File]::ReadAllText($cfgPath)
$header=[regex]::Matches($cfg,'(?ms)^\[preset\.(\d+)\]\s*\r?\n(.*?)(?=^\[|\z)')
$found=@($header | Where-Object { $_.Groups[2].Value -match '(?m)^platform="Android"\s*$' -and $_.Groups[2].Value -match ('(?m)^name="'+[regex]::Escape($PresetName)+'"\s*$') })
if ($found.Count -ne 1) { throw 'Expected exactly one named Android preset.' }
$id=$found[0].Groups[1].Value
$pattern='(?ms)^\[preset\.'+$id+'\.options\]\s*\r?\n(.*?)(?=^\[|\z)'
$match=[regex]::Match($cfg,$pattern)
if (!$match.Success) { throw 'Android options not found.' }
$old=$match.Groups[1].Value
if ($old -notmatch '(?m)^package/unique_name="com\.krasavingg\.tankobattler"\s*$') { throw 'Unexpected Android package: check the existing signing identity.' }
$oldCode=[regex]::Match($old,'(?m)^version/code=(\d+)\s*$')
if ($oldCode.Success -and $VersionCode -lt [int]$oldCode.Groups[1].Value) { throw 'versionCode cannot move backwards.' }
# Firebase setup preserves the package and release signing settings. Run first.
& (Join-Path $root 'android-push/setup.ps1')
$channel=if ($Format -eq 'aab') {'google_play'} else {'rustore'}
$channelResource=Join-Path $root 'Tankobattler/android/build/tank_push/res/values/release_channel.xml'
[IO.File]::WriteAllText($channelResource,('<resources><string name="tank_release_channel" translatable="false">'+$channel+'</string></resources>'),(New-Object System.Text.UTF8Encoding($false)))
$cfg=[IO.File]::ReadAllText($cfgPath)
$match=[regex]::Match($cfg,$pattern)
$options=$match.Groups[1].Value
function Set-Option($text,[string]$key,[string]$value){
  $p='(?m)^'+[regex]::Escape($key)+'=.*$'
  if ([regex]::IsMatch($text,$p)) { return [regex]::Replace($text,$p,($key+'='+$value)) }
  return $text.TrimEnd()+"`r`n"+$key+'='+$value+"`r`n"
}
$options=Set-Option $options 'gradle_build/use_gradle_build' 'true'
$options=Set-Option $options 'gradle_build/target_sdk' '"36"'
$options=Set-Option $options 'gradle_build/export_format' $(if ($Format -eq 'aab') {'1'} else {'0'})
$options=Set-Option $options 'architectures/arm64-v8a' 'true'
$options=Set-Option $options 'version/code' ([string]$VersionCode)
$options=Set-Option $options 'version/name' ('"'+$VersionName+'"')
$options=Set-Option $options 'package/signed' 'true'
$options=Set-Option $options 'permissions/internet' 'true'
$options=Set-Option $options 'permissions/post_notifications' 'true'
$options=$options.TrimEnd()+"`r`n`r`n"
$start=$match.Groups[1].Index
$cfg=$cfg.Substring(0,$start)+$options+$cfg.Substring($start+$match.Groups[1].Length)
[IO.File]::WriteAllText($cfgPath,$cfg,(New-Object System.Text.UTF8Encoding($false)))
Write-Host "Prepared $Format / $channel / version $VersionName / versionCode $VersionCode. Restart Godot; export RELEASE with the existing key (not debug). Verify SDK 36, arm64, 16 KB alignment and signing in Play Console."
