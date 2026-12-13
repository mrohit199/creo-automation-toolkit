# Creo Release Package

**One click in PTC Creo Parametric turns a drawing into a complete release package: PDF + DXF (all sheets) + STEP, named, foldered and zipped.** Batch mode does the same for dozens of drawings at once.

Built with **Creo.js** (PTC's JavaScript API that runs inside Creo's embedded browser) and a small PowerShell helper.

![Batch tab](docs/batch.png)

## Why

Releasing a drawing by hand means: Save As PDF with the right settings, export a DXF of every sheet, export STEP files of each model, rename everything to the naming rule, make a folder, zip it, and check nothing was missed. That is 5 to 10 minutes per drawing and easy to get wrong. This tool does it in seconds, and checks its own output.

## Features

| Tab | Mapkey | What it makes |
|---|---|---|
| **Drawing** | `rpk` | Package for the active drawing: `<DRAWING>_REV_<rev>_<date>\` + `.ZIP` (PDF, DXF, STEP) |
| **Batch** | `rpb` | For every ticked drawing: **Create packages**, **PDF only** or **STEP only** |
| **STEP files** | `rps` | STEP files of ticked parts and assemblies (solids only, no quilts or datums) |
| **Table Editor** | `rpt` | Edit the tables of the active drawing like a spreadsheet |

**`rpa` Release Package (All)** opens one page with every tab. Each tab shows its shortcut, and the user can rename it from the page (the installer rewrites the managed `config.pro` block and Creo reloads it without a restart).

- Lists drawings from the **Windchill workspace**, the working folder and the session; filter with `*` wildcards; paste a list from Excel or import CSV / XLSX.
- **PDF:** all sheets, monochrome, fonts stroked. **DXF:** every sheet as a paper-space layout in one file. **STEP:** one file per assembly.
- **Self-checks:** flags missing files, failed STEP exports, and DXFs with fewer sheets than the drawing.
- **Installer** copies the page into every Creo install and adds the mapkeys to `config.pro` between managed BEGIN/END markers (with backups).
- **Team updates:** publish a new version to a shared folder and every user's page offers a one-click update with release notes.

![Drawing tab](docs/drawing.png)

## How it works

```
 Creo mapkey (rpk)  ──►  release-package.html in Creo's browser
                           │
                           ├─ <script type="text/creojs">   reads the drawing, models, parameters,
                           │                                exports STEP through the API
                           │
                           ├─ RunMacro(...)                 replays recorded PDF / DXF export steps
                           │     └─ @SYSTEM powershell ...  renames, moves, zips, checks the files
                           │
                           └─ <script src="file:///...js">  reads the PowerShell result back into the page
```

Lessons that shaped the design (details in [creo-js-automation-skill](https://github.com/mrohit199/creo-js-automation-skill)):

- The direct PDF export API **silently writes a 0 KB file** when the file already exists (a hidden overwrite dialog). Replaying a recorded mapkey that clicks through the dialog fixes it.
- The API DXF export and plain Save As DXF write **only the current sheet**. The Publish route exports every sheet.
- Creo.js has no file-system access, so file work runs as `@SYSTEM` steps inside the same macro, and results come back as small `.js` data files the page loads.
- The Creo.js bridge is not ready at page load: the page polls a `ping()` before any real call.
- Since Creo 5, STEP export follows the session's **export profile**; the geometry flags in `STEP3DExportInstructions` are ignored. To get solids only (no quilts, datums, annotations), the page loads `release_package_step.dep_step` with `session.ExportProfileLoad()` before exporting. The profile stays active for interactive Save As STEP until Creo restarts.
- Changing a drawing table's structure from Creo.js: erase the table first, change it, display it again, then repaint the window.

## Install

Requirements: Creo Parametric 9.0 or later with Creo.js, Windows, PowerShell 5.1.

1. Download this repository (**Code → Download ZIP**) and unzip it.
2. Double-click `src/INSTALL.cmd`. Windows asks once for administrator rights (to copy into the Creo folder), then the installer asks which `config.pro` to add the mapkeys to.
3. Restart Creo and add **Release Package (All)** to the Quick Access Toolbar (Customize → Mapkeys). The single-tab mapkeys (`rpk`, `rpb`, `rps`, ...) still work on their own.

Full guide: [docs/USER-GUIDE.md](docs/USER-GUIDE.md).

### Adapting it

- **Revision parameter:** `REV_PARAM` in `release-package.html` (default `DRAWING_REV`).
- **Package name:** `DRAWING_NUMBER_RE` keeps only the number part of long drawing names.
- **Export settings:** the recorded PDF / DXF macros (`PDF_MACRO`, `DXF_MACRO`). Re-record them in Creo if your dialogs differ.

## Testing without Creo

`tools/fake-creojs.js` stands in for the Creo.js bridge, so the page runs in a normal browser (the screenshots above were made this way with Playwright, on an earlier version's look). The PowerShell helper runs under PowerShell 7 on Linux with the popups stubbed.

## Project layout

```
src/     the tool: page, PowerShell helper, installer, mapkeys, STEP export profile, version file
tools/   fake Creo.js bridge for off-Creo testing, version-file generator
docs/    user guide and screenshots
```

## License

MIT. Creo, Creo Parametric, Creo.js and Windchill are trademarks of PTC Inc. This project is not affiliated with PTC.
