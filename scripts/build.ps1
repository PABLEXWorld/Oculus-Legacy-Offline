function download_aria2c {
$release = Invoke-RestMethod -Uri "https://api.github.com/repos/aria2/aria2/releases/latest"
$entry = $release.assets | Where-Object { $_.name -like "*win-64bit*.zip" }
$name = $entry.name
$uri = $entry.browser_download_url

# Download and extract
Invoke-WebRequest -Uri $uri -OutFile $name
Expand-Archive -Path $name -DestinationPath "." -Force

$name = [System.IO.Path]::GetFileNameWithoutExtension($name)
Copy-Item -Path "$name\aria2c.exe" -Destination "aria2c.exe"

Remove-Item -Path ($name + ".zip") -Force -ErrorAction SilentlyContinue
Remove-Item -Path ($name) -Recurse -Force -ErrorAction SilentlyContinue
}

function clean_build_dirs {
    if (Test-Path ("oculus_src")) {
        Remove-Item -Path "oculus_src" -Recurse -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path ("oculus_redist")) {
        Remove-Item -Path "oculus_redist" -Recurse -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path ("oculus")) {
        Remove-Item -Path "oculus" -Recurse -Force -ErrorAction SilentlyContinue
    }
    $null = New-Item -Path ("oculus_src") -ItemType Directory -Force
    $null = New-Item -Path ("oculus_src\manifests") -ItemType Directory -Force
    $null = New-Item -Path ("oculus_redist") -ItemType Directory -Force
    $null = New-Item -Path ("oculus") -ItemType Directory -Force
}

function download_manifests {
    Param (
    $setup
    )
    if (Test-Path ("dlScript.txt")) {
        Remove-Item -Path "dlScript.txt" -Force -ErrorAction SilentlyContinue
    }

    # Download script for application manifests
    foreach ($app in $setup.applications) {
        $dest = ("oculus_src\manifests\" + $app.canonical_name)
    
        Add-Content -Path "dlScript.txt" -Value ($app.manifest_uri + "`r`n  out=" + $dest + ".zip")
    }

    # runspaces are ass and they love to hang on me, so let aria2c handle it
    .\aria2c.exe --no-conf --log-level=info -x16 -s16 -j5 -c -R --input-file=dlScript.txt
}

# Unzip the manifests, not multithreaded because it's fast enough, 
# and also because as previously mentioned, runspaces are ass
function unzip_manifests {
    Param (
    $setup
    )
    foreach ($app in $setup.applications) {
        $dest = ("oculus_src\manifests\" + $app.canonical_name)

        Expand-Archive -Path ($dest + ".zip") -DestinationPath "oculus_src\manifests" -Force
        Copy-Item -Path "oculus_src\manifests\manifest.json" -Destination ($dest + ".json")

        $null = New-Item -Path ("oculus_src\" + $canonical_name) -ItemType Directory -Force
        if (Test-Path ($dest + ".zip")) {
            Remove-Item -Path ($dest + ".zip") -Force -ErrorAction SilentlyContinue
        }
    }
}

# TODO: This is slow AF. Added Write-Output just to let the user know something is happening. But how do I actually make it faster?
function download_segments {
    Param (
    $setup
    )
    if (Test-Path ("dlScript.txt")) {
        Remove-Item -Path "dlScript.txt" -Force -ErrorAction SilentlyContinue
    }
    Write-Output "Building download list..."
    foreach ($app in $setup.applications) {
        Write-Output $app.canonical_name
        $dest = ("oculus_src\" + $app.canonical_name)

        # Parse application manifest
        $manifest = Get-Content ("oculus_src\manifests\" + $app.canonical_name + ".json") -Raw | ConvertFrom-Json

        foreach ($file in $manifest.files.PSObject.Properties) {
            Write-Output $file.Name
            foreach ($segment in $file.Value.segments) {
                Add-Content -Path "dlScript.txt" -Value ($app.segments_base_uri + "&segment_sha256=" + $segment[1] + "&access_token=OC|1582076955407037|" + "`r`n  out=" + $dest + "\" + $segment[1])
            }
        }
    }

    .\aria2c.exe --no-conf --log-level=info -x16 -s16 -j5 -c -R --input-file=dlScript.txt
}

function download_redists {
    Param (
    $setup
    )
    if (Test-Path ("dlScript.txt")) {
        Remove-Item -Path "dlScript.txt" -Force -ErrorAction SilentlyContinue
    }
    
    $dest = "oculus_redist\"
    foreach ($redist in $setup.redistributables) {
        Add-Content -Path "dlScript.txt" -Value ($redist.uri + "`r`n  out=" + $dest + $redist.canonical_name + ".exe")
    }

    .\aria2c.exe --no-conf --log-level=info -x16 -s16 -j5 -c -R --input-file=dlScript.txt
}

# Microsoft is apparently fucking stupid, so I need this. Shamelessly copied from Gemini
function New-CabFile {
    param (
        [Parameter(Mandatory=$true)]
        [string]$SourceFolder,

        [Parameter(Mandatory=$true)]
        [string]$OutputCabPath
    )

    $ddfPath = Join-Path $env:TEMP "cab_directives.ddf"
    $cabName = Split-Path $OutputCabPath -Leaf
    $cabDir  = Split-Path $OutputCabPath -Parent

    # Build the DDF configuration
    $ddfContent = @"
.OPTION EXPLICIT
.Set CabinetNameTemplate=$cabName
.Set DiskDirectory1=$cabDir
.Set MaxDiskSize=0
.Set Cabinet=on
.Set Compress=on
.Set CompressionType=MSZIP
.Set RptFileName=$(Join-Path $env:TEMP "setup.rpt")
.Set InfFileName=$(Join-Path $env:TEMP "setup.inf")
"@

    # Append all files from the source folder
    $files = Get-ChildItem -Path $SourceFolder -File -Recurse
    foreach ($file in $files) {
        $ddfContent += "`r`n`"$($file.FullName)`" `"$($file.Name)`""
    }

    # Write DDF using ASCII encoding (required by makecab.exe) and execute
    $ddfContent | Out-File -FilePath $ddfPath -Encoding ASCII
    makecab.exe /F $ddfPath

    # Clean up temporary directive file
    Remove-Item -Path $ddfPath -Force
    Remove-Item -Path $(Join-Path $env:TEMP "setup.rpt") -Force -ErrorAction SilentlyContinue
    Remove-Item -Path $(Join-Path $env:TEMP "setup.inf") -Force -ErrorAction SilentlyContinue
}


function package_cabs {
    Param (
    $setup
    )
    New-CabFile -SourceFolder "oculus_src\manifests" -OutputCabPath "oculus\OculusSetup.cab"
    $count = 1
    foreach ($app in $setup.applications) {
        New-CabFile -SourceFolder ("oculus_src\" + $app.canonical_name) -OutputCabPath ("oculus\OculusSetupData" + $count + ".cab")
        $count++
    }
    New-CabFile -SourceFolder "oculus_redist" -OutputCabPath ("oculus\OculusSetupData" + $count + ".cab")
}


if (-Not (Test-Path("aria2c.exe"))) {
    download_aria2c
}

clean_build_dirs

# Download original Oculus Setup.exe
Invoke-WebRequest "https://www.oculus.com/download_app/?id=1582076955407037" -OutFile oculus\Setup.exe

# Download bootstrap manifest
Invoke-WebRequest "https://graph.oculus.com/bootstrap_installer_config?channel_name=LIVE&access_token=OC|1582076955407037|" -OutFile oculus_src\manifests\OculusSetup.json

# Parse bootstrap manifest
$setup = Get-Content oculus_src\manifests\OculusSetup.json -Raw | ConvertFrom-Json

download_manifests -setup $setup

unzip_manifests -setup $setup

download_segments -setup $setup

download_redists -setup $setup

Remove-Item -Path "dlScript.txt" -Force -ErrorAction SilentlyContinue

package_cabs -setup $setup

Copy-Item -Path "scripts\install.cmd" -Destination "oculus\install.cmd"

Remove-Item -Path "oculus_src" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "oculus_redist" -Recurse -Force -ErrorAction SilentlyContinue
Write-Output "Done!"