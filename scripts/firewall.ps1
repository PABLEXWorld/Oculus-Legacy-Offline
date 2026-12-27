if (!([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

foreach ($file in Get-ChildItem -Recurse ((Get-ItemProperty "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Oculus VR, LLC\Oculus").Base) -include *.exe) {
    New-NetFirewallRule -Program \"$file\" -DisplayName \"$file\" -Profile @('Domain', 'Private', 'Public') -Direction Outbound -Action Block
}