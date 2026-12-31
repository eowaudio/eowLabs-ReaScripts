# eowLabs CueStationQR v1.2.0

Release date: 2026.12.30.
A utility for creating and managing multiple REAPER headphone cue mixes with individual web-based mix control for each artist.

## License

Source-available proprietary freeware. Free for authorized personal and professional/commercial use. See LICENSE.txt and THIRD_PARTY_NOTICES.txt. The designated QR encoder block is separately MIT-licensed.

## Release contents

- CueStationQR_eowLabs.lua — engineer action, including the complete User Manual.
- CueStationQR_Hardware_Outputs_eowLabs_v1.2.0.lua — one-shot metadata action used by the musician page.
- CueStationQR.html — musician page. The deployed filename is CueStationQR.html.
- CueStationQR_eowLabs_v1.2.0_User_Manual.pdf — identical to the PDF embedded in the Lua action.
- LICENSE.txt — software license, terms of use and disclaimer.
- THIRD_PARTY_NOTICES.txt — third-party and embedded font credits; MIT QR encoding notice.
- CHANGELOG.md — release history.

## Manual installation (macOS, Windows, Linux)

Read the User Manual and license before installing. REAPER 7.x (development target 7.86) and a compatible ReaImGui installation with image and docking support are required. ReaPack is recommended for installing ReaImGui; js_ReaScriptAPI is optional for native file browsing and dock restoration.

1. In REAPER, use Options > Show REAPER resource path in explorer/finder. Create the Scripts/eowLABS/CueStationQR folder if needed. Copy the engineer action, metadata helper, and CueStationQR.html there.
2. In the Main Action List, use New action > Load ReaScript to register both Lua files. Run CueStationQR and accept the agreement. Launching CueStationQR writes, registers, and runs the metadata helper.
3. In Preferences > Control/OSC/web, add or configure REAPER's Web browser interface if needed, using the desired HTTP port. CueStationQR installs CueStationQR.html into the User Pages folder on launch. You can also copy that file there yourself.
4. Run the main CueStationQR action. Use the in-script manual or the supplied PDF for mix creation, management, presets, QR generation and connection verification.

For initial testing, use a disposable REAPER project. Confirm all cue outputs, safe monitor levels, the artist's assigned mix and independent receive controls before working in a live session.

## ReaPack

Import `https://raw.githubusercontent.com/eowaudio/eowLabs-ReaScripts/main/index.xml` and install CueStationQR from the eowLABS/CueStationQR category. ReaPack installs the engineer action, metadata helper, musician page, license, and third-party notices to `Scripts/eowLABS/CueStationQR`.

## User Manual

Open the User Manual from CueStationQR. The standalone PDF is provided for convenience. No separate PDF installation is required.
