Hungry Europans – Companion Plant Network Fix 0.1.1

This add-on targets Barotrauma 1.15.33.2 (Steam build 26920098) on Windows and Hungry Europans 2.0.50 (Workshop ID 2954998725). It uses the official Barotrauma plugin loader. Both client and server should enable the same add-on. Follow the game's assembly approval prompt if it appears.

For supported Hungry Europans plants, stored plant limits can differ from the current prefab value. The add-on uses the prefab value for the native network offset while the stored value still governs gameplay. Save files need no conversion. If a heavily edited plant exceeds the native offset capacity, the server reports the unsupported state rather than wrapping that offset.

Install the extracted HE_Companion_Plant_Network_Fix folder under LocalMods. Activate Hungry Europans and then the add-on on both ends. Restart the game and server before joining. Remove or disable RC1 before use. To roll back, end the round, disable this add-on on both ends and restart. Keep your existing backup when testing older campaigns.

Build with Windows PowerShell 5.1 and .NET SDK 8.0.428, using the exact game installation as input:
  powershell.exe -NoProfile -File .\Build.ps1 -GamePath "E:\SteamLibrary\steamapps\common\Barotrauma" -OutputDir ".\build" -NoInstall
