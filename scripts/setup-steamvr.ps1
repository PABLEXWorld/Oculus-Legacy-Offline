if (Test-Path ("steamcmd")) {
    Remove-Item -Path "steamcmd" -Recurse -Force -ErrorAction SilentlyContinue
}

if (Test-Path ("steamcmd.zip")) {
    Remove-Item -Path "steamcmd.zip" -Force -ErrorAction SilentlyContinue
}
$null = New-Item -Path ("steamcmd") -ItemType Directory -Force

Invoke-WebRequest "https://client-update.steamstatic.com/installer/steamcmd.zip" -OutFile steamcmd.zip

Expand-Archive -Path "steamcmd.zip" -DestinationPath "steamcmd" -Force
Remove-Item -Path "steamcmd.zip" -Force -ErrorAction SilentlyContinue

# Let SteamCMD cook. Valve allowing anonymous downloads like this is just the best. Thank you GabeN!
cd steamcmd
.\steamcmd.exe +force_install_dir ..\steamvr +login anonymous +app_update 250820 validate +quit
cd ..

Remove-Item -Path "steamcmd" -Recurse -Force -ErrorAction SilentlyContinue