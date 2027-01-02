<#
    .SYNOPSIS
    Build Morphe app using latest components:
      * YouTube (latest supported);
      * Morphe Desktop (CLI);
      * Morphe Patches;
      * Morphe microG GmsCore;
      * Azul Zulu.

    .NOTES
    After compiling, microg.apk and compiled youtube-morphe.apk will be located in "Script location folder\Youtube-Morphe"

    .LINKS
    https://github.com/MorpheApp
#>

# Requires -Version 5.1
# Doesn't work on PowerShell 7.2 due it doesn't contains IE parser engine. You have to use a 3rd party module to make it work like it's presented in CI/CD config: AngleSharp

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

if ($Host.Version.Major -eq 5)
{
    # Progress bar can significantly impact cmdlet performance
    # https://github.com/PowerShell/PowerShell/issues/2138
    $Script:ProgressPreference = "SilentlyContinue"
}

# Download all files to "Script location folder\Youtube-Morphe"
$CurrentFolder = Split-Path $MyInvocation.MyCommand.Path -Parent
if (-not (Test-Path -Path "$CurrentFolder\Youtube-Morphe"))
{
    New-Item -Path "$CurrentFolder\Youtube-Morphe" -ItemType Directory -Force
}

Write-Host "" -ForegroundColor Green
Write-Host "Downloading Morphe CLI" -ForegroundColor Green
# https://github.com/MorpheApp/morphe-cli
$Parameters = @{
    Uri             = "https://api.github.com/repos/MorpheApp/morphe-desktop/releases/latest"
    UseBasicParsing = $true
    Verbose         = $true
}
$apiResult = Invoke-RestMethod @Parameters
$URL = ($apiResult.assets | Where-Object -FilterScript {$_.content_type -eq "application/java-archive"}).browser_download_url | Select-Object -First 1
$CLI_TAG = $apiResult.tag_name
$Parameters = @{
    Uri             = $URL
    Outfile         = "$CurrentFolder\Youtube-Morphe\morphe-cli.jar"
    UseBasicParsing = $true
    Verbose         = $true
}
Invoke-RestMethod @Parameters

Write-Host "" -ForegroundColor Green
Write-Host "Downloading Morphe patches" -ForegroundColor Green
# https://github.com/MorpheApp/morphe-patches
$Parameters = @{
    Uri             = "https://api.github.com/repos/MorpheApp/morphe-patches/releases/latest"
    UseBasicParsing = $true
    Verbose         = $true
}
$apiResult = Invoke-RestMethod @Parameters
$URL = ($apiResult.assets | Where-Object -FilterScript {$_.content_type -eq "application/dash-patch+xml"}).browser_download_url
$PATCHES_TAG = $apiResult.tag_name
$Parameters = @{
    Uri             = $URL
    Outfile         = "$CurrentFolder\Youtube-Morphe\morphe-patches.mpp"
    UseBasicParsing = $true
    Verbose         = $true
}
Invoke-RestMethod @Parameters

Write-Host "" -ForegroundColor Green
Write-Host "Downloading Morphe MicroG" -ForegroundColor Green
# https://github.com/MorpheApp/morphe-microg
$Parameters = @{
    Uri             = "https://api.github.com/repos/MorpheApp/morphe-microg/releases/latest"
    UseBasicParsing = $true
    Verbose         = $true
}
$apiResult = Invoke-RestMethod @Parameters
$URL = ($apiResult.assets | Where-Object -FilterScript {$_.name -eq "microg-$($apiResult.tag_name).apk"}).browser_download_url
$MICROG_TAG = $apiResult.tag_name
$Parameters = @{
    Uri             = $URL
    Outfile         = "$CurrentFolder\Youtube-Morphe\microg.apk"
    UseBasicParsing = $true
    Verbose         = $true
}
Invoke-RestMethod @Parameters

# Sometimes older version of zulu-jdk causes conflict, so remove older version before proceeding.
if (Test-Path -Path "$CurrentFolder\Youtube-Morphe\jdk")
{
    Remove-Item -Path "$CurrentFolder\Youtube-Morphe\jdk" -Recurse -Force
}

Write-Host "" -ForegroundColor Green
Write-Host "Downloading Azul Zulu" -ForegroundColor Green
# https://github.com/ScoopInstaller/Java/blob/master/bucket/zulu-jdk.json
$Parameters = @{
    Uri             = "https://raw.githubusercontent.com/ScoopInstaller/Java/master/bucket/zulu-jdk.json"
    UseBasicParsing = $true
    Verbose         = $true
}
$apiResult = Invoke-RestMethod @Parameters
$URL = $apiResult.architecture."64bit".url
$ZULU_TAG = $apiResult.version
$Parameters = @{
    Uri             = $URL
    Outfile         = "$CurrentFolder\Youtube-Morphe\jdk_windows-x64_bin.zip"
    UseBasicParsing = $true
    Verbose         = $true
}
Invoke-RestMethod @Parameters

# Expand jdk_windows-x64_bin archive
$Parameters = @{
    Path            = "$CurrentFolder\Youtube-Morphe\jdk_windows-x64_bin.zip"
    DestinationPath = "$CurrentFolder\Youtube-Morphe\jdk"
    Force           = $true
    Verbose         = $true
}
Expand-Archive @Parameters

Remove-Item -Path "$CurrentFolder\Youtube-Morphe\jdk_windows-x64_bin.zip" -Force

# Find latest supported YouTube APK version
Write-Host "" -ForegroundColor Green
Write-Host "Getting latest supported YouTube APK version" -ForegroundColor Green
$patches_list = & "$CurrentFolder\Youtube-Morphe\jdk\zulu*win_x64\bin\java.exe" `
-jar "$CurrentFolder\Youtube-Morphe\morphe-cli.jar" list-patches `
--patches "$CurrentFolder\Youtube-Morphe\morphe-patches.mpp" `
--with-descriptions `
--with-packages `
--with-versions `
-f "com.google.android.youtube"
$LatestSupported = [regex]::Matches($patches_list, "\d{2}\.\d{2}\.\d{2,3}") | ForEach-Object { $_.Value } | Sort-Object -Descending -Unique | Select-Object -First 1

Write-Host "" -ForegroundColor Green
Write-Host "Download 'nodpi' version from: https://www.apkmirror.com/apk/google-inc/youtube/youtube-$($LatestSupported.replace('.', '-'))-release/" -ForegroundColor Green
Write-Host "Place the file in the 'Morphe' folder with the name 'youtube.apk'." -ForegroundColor Green
Write-Host "Press Enter to continue." -ForegroundColor Green
Read-Host

# Let's create patched APK
Write-Host "" -ForegroundColor Green
Write-Host "Creating patched APK" -ForegroundColor Green
& "$CurrentFolder\Youtube-Morphe\jdk\zulu*win_x64\bin\java.exe" `
-jar "$CurrentFolder\Youtube-Morphe\morphe-cli.jar" patch `
--patches "$CurrentFolder\Youtube-Morphe\morphe-patches.mpp" `
--disable "Alternative thumbnails" `
--disable "Custom branding" `
--disable "Change header" `
--disable "Shorts autoplay" `
--disable "Theme" `
--temporary-files-path "$CurrentFolder\Youtube-Morphe\Temp" `
--out "$CurrentFolder\Youtube-Morphe\youtube-morphe.apk" `
"$CurrentFolder\Youtube-Morphe\youtube.apk"

# Open working directory with builded files
# Invoke-Item -Path "$CurrentFolder\Youtube-Morphe"

$Files = @(
    "$CurrentFolder\Youtube-Morphe\Temp",
    "$CurrentFolder\Youtube-Morphe\jdk",
    "$CurrentFolder\Youtube-Morphe\morphe-cli.jar",
    "$CurrentFolder\Youtube-Morphe\morphe-patches.mpp",
    "$CurrentFolder\Youtube-Morphe\youtube.apk"
)
Remove-Item -Path $Files -Recurse -Force

Write-Host ""
Write-Host "Youtube: $LatestSupported" -ForegroundColor Green
Write-Host "Morphe CLI: $CLI_TAG" -ForegroundColor Green
Write-Host "Morphe Patches: $PATCHES_TAG" -ForegroundColor Green
Write-Host "Morphe MicroG: $MICROG_TAG" -ForegroundColor Green
Write-Host "Zulu JDK: $ZULU_TAG" -ForegroundColor Green

Write-Host ""
Write-Warning -Message "Latest available youtube-morphe.apk & microg.apk are ready in `"$CurrentFolder\Youtube-Morphe`""
