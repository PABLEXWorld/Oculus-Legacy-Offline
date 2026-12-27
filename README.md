# Oculus/Meta Horizon Link - offline install and usage without a Meta account

The [Oculus setup](https://www.oculus.com/download_app/?id=1582076955407037) is actually just a tiny self-extracting wrapper containing the actual .NET Framework-based setup program, labelled `_Setup` by the OculusSetup log files (a sorry attempt at obfuscation by Meta? I don't know). In an attempt to reverse-engineer a way to install the legacy Oculus VR headset drivers to a computer without an Internet connection, I've used dnSpy to decompile _Setup back to a Visual Studio C# project, and to my surprise, there's an actual undocumented offline mode hidden in this installer.

## Privacy caveat

- Even in offline mode, analytics is initialised and posts queued events to `https://graph.facebook.com/logging_client_events`. So disconnect from the Internet while running the Oculus setup if you care about your privacy, then after setup but before restoring your connection, block all outbound traffic for the Meta apps using the `firewall.cmd` script.

## Assembling your own offline install bundle

Download the source code of this repository from Releases, and on another computer with an Internet connection, run `build.cmd`. It'll download everything from Meta and create the extra CAB files required for offline installation for you.  
You'll find the offline setup files in the `oculus` folder. Install on your target (offline) system using the provided `install.cmd` script.

## Using Meta Horizon Link without a Meta account or Internet access: 

Open `block_dash.reg`, and accept to merge the registry entries. Then close the Meta Horizon Link app if it's open.

Alternatively: 
- Open "Registry Editor", go to HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Oculus VR, LLC\Oculus\Config.
- Inside the view with the keys and values, right click and create a new DWORD called PreventDashLaunch and set it to 1.

This will kill the Oculus Dash and prevent it from working, but the Meta Horizon Link app will still open up and ask to log in. **Leave it open on the login prompt and ignore it, then install SteamVR.**  
Any DRM-free VR games can run in this state entirely offline, but you'll be unable to setup your room configuration without SteamVR.

## SteamVR? How do I install and use SteamVR without a Steam account or an Internet connection?

On another computer with an Internet connection, run `setup-steamvr.cmd`. It'll download SteamVR for you.  
If it fails to download with a "Failed to install app '250820' (Missing configuration)", just run the script again. It tends to do that seemingly at random.  
You'll find the primary SteamVR entrypoint in `steamvr\bin\win64\vrmonitor.exe`. Copy the `steamvr` folder to your offline system, and make a shortcut to `vrmonitor.exe` on your desktop.  
Run `vrmonitor.exe` to start SteamVR, set SteamVR as the default OpenXR runtime, then run `steamvr\tools\steamvr_room_setup\win64\steamvr_room_setup.exe` to setup your headset.  
That's it! SteamVR is now ready, and you can use the SteamVR interface without the need to install, open or log into Steam.  
Full explainer on the Oculus/SteamVR offline install processes below: 

## Oculus Setup: Two offline modes

| Mode | Conditions | Required files |
| --- | --- | --- |
| **CAB bundle** (automatic) | `OculusSetup.cab` exists next to the setup executable | `OculusSetup.cab`, `OculusSetupData1.cab`, `OculusSetupData2.cab`, ... |
| **`/SourceFolder`** (explicit) | `/SourceFolder <dir>` (or `--SourceFolder <dir>`) and no `OculusSetup.cab` next to the setup executable | An unpacked folder with manifests, payloads, and redistributables |

The CAB bundle mode seems like the intended offline distribution mode, while `/SourceFolder` appears to be a developer testing/shortcut mode. The setup program checks for a valid Authenticode signature on the CAB files. An unsigned `OculusSetup.cab` will cause an error unless `/DisableCertCheck` is passed.

- The outer `Setup.exe` extracts the embedded `_Setup.exe` to `%TEMP%\OculusSetup-<random GUID>\Setup.exe` and launches it with `--setupPath "<path to the original Setup.exe>"`. The installer extracts its own libraries, then looks for CABs beside `--setupPath`, so put them next to `Setup.exe`.
- `OfflineMode` is true when `File.Exists(Path.Combine(Path.GetDirectoryName(SetupPath), "OculusSetup.cab"))`, so existence alone is enough.
- The relevant installer options are case-sensitive and accept `/` or `--`: `/SourceFolder`, `/unattended`, `/diagnostic`, `/uninstall`, `/repair`, `/noupdates`, `/bypassHotfixCheck`, `/deleteUserData`, `/locale`, `/drive`, `/sandbox`, `/setupPath`, `/DisableCertRevocationCheck`, `/DisableCertCheck`, `/RepairRuntimeOnly`.

## CAB bundle layout

```
<folder containing Setup.exe>
  Setup.exe
  OculusSetup.cab
  OculusSetupData1.cab
  OculusSetupData2.cab
  ...
```

### `OculusSetup.cab` (config CAB)

Root of the CAB:

- `OculusSetup.json` - bootstrap config, downloaded from the following URL: https://graph.oculus.com/bootstrap_installer_config?channel_name=LIVE&access_token=OC|1582076955407037|
- One `<canonical_name>.json` for every application manifest listed in
  `OculusSetup.json`'s `applications` array.

### `OculusSetupData1.cab`, `OculusSetupData2.cab`, ... (data CABs)

Root of the data CABs:

- **Segment files** - one file per segment used by any application manifest.
  The filename is the segment's `strongHash` (64 lowercase hex characters, no
  extension).
- **Redistributable installers** - one `<canonical_name>.exe` per entry in
  `OculusSetup.json`'s `redistributables` array.

### Segment file format

The segment files downloaded by the Setup program are ordinary zlib streams that are decompressed and then concatenated together to assemble the installation files.  
Manifest segment structure: 
```json
[
  shortHash,
  strongHash,
  compressedSize
]
```

## `/SourceFolder` layout

```text
<SourceFolder>\
  oculus-librarian.json          # every top-level *.json is treated as an app manifest
  oculus-runtime.json
  oculus-drivers.json
  oculus-home.json
  oculus-client.json
  <canonical_name>.exe           # redistributable payloads
  oculus-librarian\              # payload directory named after the app canonical name
    bin\Example.exe              # path = manifest file key
```

- No need for a main `OculusSetup.json` file in this case.

## Install notes
- Only the CABs are verified by the installer by default. In `/SourceFolder` mode, all files are copied without signature, hash or size verification.
- Genuine offline distribution depends on Meta-signed CABs. To my knowledge Meta has never distributed the signed offline setup files.

## SteamVR
SteamVR was actually the easy part. On a computer with access to the Internet, download [SteamCMD](https://client-update.steamstatic.com/installer/steamcmd.zip), unzip it and run `steamcmd.exe`.  
Next, type the following commands into the SteamCMD console: 
```
force_install_dir ..\steamvr
login anonymous
app_update 250820 validate
```
Copy the `steamvr` folder to your offline system and use it as per the previous instructions.
