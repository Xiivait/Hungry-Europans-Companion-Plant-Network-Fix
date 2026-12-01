# Hungry Europans - Companion Plant Network Fix 0.1.1

Source code for the independent [Steam Workshop compatibility add-on](https://steamcommunity.com/sharedfiles/filedetails/?id=3849298918).

## What the fix does

The server can load a saved `Growable.MaximumVines` value that differs from the current prefab value on the client. This can change the width of the encoded vine offset, misalign the plant event and disconnect the client. The C# Harmony transpiler substitutes the prefab limit for the relevant native network reads and writes while keeping the saved limit for normal growth. No save-file conversion is required.

## Compatibility

- Barotrauma 1.15.33.2 (Steam build 26920098), Windows client and dedicated server.
- Hungry Europans 2.0.50 (Workshop ID 2954998725); 15 supported plant identifiers.
- Uses Barotrauma's official plugin loader. Enable the add-on on both ends, after Hungry Europans, then restart both processes. Approve the plugin if prompted.
- Very large edited legacy plant states may exceed native offset capacity; the server rejects an unrepresentable offset instead of wrapping it. Other game/mod versions and Linux are outside the tested scope.

## Build

Use Windows PowerShell 5.1, the .NET SDK 8.0.428, and a matching Barotrauma installation containing the assemblies listed in `references.sha256.json`. The build script checks reference hashes and version before compiling. Game assemblies are not redistributed.

```powershell
powershell.exe -NoProfile -File .\Build.ps1 -GamePath "C:\SteamLibrary\steamapps\common\Barotrauma" -OutputDir ".\build" -NoInstall
```

Adjust `-GamePath` to your installation. `-NoInstall` leaves LocalMods untouched. See `README.txt` for installation and rollback instructions.

## Verification

The development test report records a real Windows dedicated-server/client reproduction with a legacy seed (saved limit 4, current prefab limit 24), successful growth and health events with the patch, a controlled 32/24 case, reconnection, and rollback. The exact original incident packet and full historical campaign were not reproduced. This is not a claim of exhaustive compatibility.

The two binaries from the author's supplied Workshop upload archive match the corresponding tested candidate binaries byte for byte. Their SHA-256 checksums are:

- `HECompanionPlantNetworkFix.Client.dll`: `36fde5eb9783e63d0c8ed0925205333b4e9a02e08696639c0245dc9895b0c8fb`
- `HECompanionPlantNetworkFix.Server.dll`: `5c1052a774d6f6647b86b7913981156e5201172ddecf718e532ebc5f891af178`

The original production source/build files are preserved from the associated 0.1.1 source archive. A fresh independent rebuild has not been performed as part of this source publication preparation.

Made with AI assistance.

## Integration permission

I explicitly grant ]|M|[ permission to integrate this fix into Hungry Europans.
