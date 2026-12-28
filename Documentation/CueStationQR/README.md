# eowLabs CueStationQR v1.0.0

Release date: 20270103 (January 3, 2027).
A holistic utility for creating and managing multiple REAPER headphone cue mixes with individual web based mix control for each artist.

## License

Source-available proprietary freeware. Free for authorized personal and professional/commercial use. See LICENSE.txt and THIRD_PARTY_NOTICES.txt. The designated QR encoder block is separately MIT-licensed.

## Release contents

- CueStationQR_eowLabs_v1.0.0.lua — engineer action, including the complete User Manual.
- CueStation_Hardware_Outputs_eowLabs_v0.1.0-alpha.3.lua — tested one-shot metadata action used by the musician page.
- User Pages/CueStation_Musician_v0.4.0-alpha.1.html — tested musician page (internal version 0.4.0-alpha.4); the deployed filename stays unchanged to preserve existing QR links.
- CueStationQR_eowLabs_v1.0.0_User_Manual.pdf — identical to the PDF embedded in the Lua action.
- LICENSE.txt — software license, terms of use and disclaimer.
- THIRD_PARTY_NOTICES.txt — third-party and embedded font credits; MIT QR encoding notice.
- CHANGELOG.md — release history.
- Testing/ — optional automated regression suites and results.

## Manual installation (macOS, Windows, Linux)

Read the User Manual and license before installing. REAPER 7.x (development target 7.86) and a compatible ReaImGui installation with image and docking support are required. ReaPack is recommended for installing ReaImGui; js_ReaScriptAPI is optional for native file browsing and dock restoration.

1. In REAPER, use Options > Show REAPER resource path in explorer/finder. Create the Scripts/eowLabs/CueStationQR folder if needed. Copy both Lua actions there.
2. In the Main Action List, use New action > Load ReaScript to register both Lua files. Run CueStationQR and accept the agreement, then run the metadata action once to register its command identity; it exits and is invoked on demand by the musician page. Do not run a resident WebBridge.
3. In Preferences > Control/OSC/web, add or configure REAPER's Web browser interface if needed, using the desired HTTP port. Use its User Pages folder button and copy the supplied HTML into that folder. Keep its deployed filename exactly as supplied. Retain working settings if upgrading.
4. Run the main CueStationQR action. Use the in-script manual or the supplied PDF for mix creation, management, presets, QR generation and connection verification.

For initial testing, use a disposable REAPER project. Confirm all cue outputs, safe monitor levels, the artist's assigned mix and independent receive controls before working in a live session.

## Updating from the approved alpha release

Close the older engineer action before running the new version. If it was set to launch at REAPER startup, disable the old action's startup entry and enable startup in v1.0.0. Retarget existing shortcut, toolbar and dock assignments where applicable. Existing cue metadata, QR URLs, preset files and display settings are retained. Update the supplied musician page and metadata helper in place to receive the revised notices; keep the deployed filenames and avoid duplicate registered actions.

The musician page and metadata helper retain their tested functionality and internal component version labels; only notices and packaging metadata have been revised. Global preset format 1 remains readable; format 2 also stores font size and background color. Back up REAPER projects and preset files before upgrading.

## User Manual

Open the collapsed User Manual section at the bottom of CueStationQR. Select a chapter to read the text in the embedded scrollable panel. Open Full PDF Manual extracts the embedded PDF on demand into the REAPER resource directory and opens it in the operating system's associated PDF viewer. A different existing file of the same name is never overwritten. No separate PDF installation is required. The standalone PDF is provided for convenience. The same revised agreement appears in both readers, LICENSE.txt, the engineer action first-launch dialog and the musician page. Acceptance is saved locally against the current license revision. Third-party notices accompany the package.

## ReaPack

The manual describes the intended eowLabs package organization and installation/update workflow. The repository URL and published package are not yet available; use the manual installation steps above until publication.

## Validation

See Testing/CueStationQR_v1.0.0_Validation_Results.txt for the regression results. Live REAPER/ReaImGui, physical audio-interface, native PDF viewer and musician-device checks remain to be performed.

To rerun from the extracted ZIP root, use Lua 5.3+ and Node.js. Set CUESTATION_PRESET_TEST_DIR to an empty writable temporary folder containing a CueStationQRPresets subfolder, and pass an empty writable scratch folder to the workflow suite (replace /path/to/scratch with the actual directory). Use shell-appropriate syntax on your OS.

    lua Testing/CueStationQR_Workflow_Regression_v1.0.0.lua /path/to/scratch
    lua Testing/CueStationQR_Preset_Regression_v1.0.0.lua
    lua Testing/CueStationQR_Creation_Regression_v1.0.0.lua
    lua Testing/CueStationQR_Network_Regression_v1.0.0.lua
    lua Testing/CueStation_Hardware_Outputs_Regression_v0.1.0-alpha.3.lua
    node Testing/CueStationQR_Native_Web_Regression_v0.4.0-alpha.4.js "User Pages/CueStation_Musician_v0.4.0-alpha.1.html"
