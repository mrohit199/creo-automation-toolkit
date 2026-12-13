# Release Package v1.14.0 - setup and use

Release files for Creo drawings, made from inside Creo. The page has three tabs:

| Tab | Mapkey | What it makes |
|---|---|---|
| **Drawing** | `rpk` | A release package for the active drawing: PDF + DXF + STEP, as a folder and a ZIP |
| **Batch** | `rpb` | For drawings ticked in your workspace list: **Create packages**, **PDF only** or **STEP only** |
| **STEP files** | `rps` | STEP files of parts and assemblies ticked in your workspace list |

All file names are UPPER CASE. Everything is saved in Creo's working directory:

```
DWG-1001-BRACKET-MAIN_REV_1_2026-10-27\      package folder (PDF, DXF, STEP)
DWG-1001-BRACKET-MAIN_REV_1_2026-10-27.ZIP   same files, zipped
PDF_2026-10-27\                         PDF only   - one PDF per drawing
STEP_2026-10-27\                        STEP only and STEP files tab - one STP per model
```

- **PDF:** all sheets, monochrome, fonts stroked.
- **DXF:** all sheets in one file (each sheet is a layout).
- **STEP:** each assembly is one STEP file; its sub-parts are not exported separately.

## What's new since v1.5.2

- **One page for everything (v1.11):** mapkey `rpa` opens every tab on one page, on the tab used last. Each tab's shortcut is shown in the bar under the tabs and can be changed there; **Load now** applies it to the running Creo.
- **Table Editor tab (v1.13, `rpt`):** pick a table in the active drawing and edit it like a spreadsheet.
- **STEP solids only (v1.14):** STEP files no longer contain quilts, datums, annotations, hidden entities, parameters or construction bodies. The installer ships `release_package_step.dep_step`, and the page loads it as the session's STEP export profile before exporting. It stays the STEP profile for File > Save As > STEP until Creo restarts.

The full change list is in `src/release_package_version.js` (also shown in the page's update dialog).

## Reading the results

Each output shows as a small file icon (**STP**, **PDF**, **DXF**, **ZIP**) with a mark on its corner:

| Mark | Meaning |
|---|---|
| green check | Done |
| amber ! | Done, but check it: hover over the icon to see why (for example "DXF - only 1 of 2 sheets exported") |
| red cross | Failed: hover over the icon for the reason |
| spinner | Working on it |
| dashed icon | Nothing to make (for example no STP files selected) |

A number on the STP icon is how many STEP files were made. After a batch, the bottom bar shows the totals and an **Open folder** button.

## What's in the install package

| File | What it is |
|---|---|
| `INSTALL.cmd` | Double-click to install. Copies the tool into Creo and adds the mapkeys to your `config.pro`. |
| `install.ps1` | Used by `INSTALL.cmd`. |
| `release-package.html` | The tool page that runs inside Creo. |
| `release_package.ps1` | Renames, moves, zips and checks the files. |
| `release_package_step.dep_step` | STEP export profile: solids only. |
| `table-editor.html` | Forwards an older Table Editor mapkey to the Table Editor tab. |
| `release_package_mapkey.pro` | The mapkeys, between BEGIN/END marker lines. The installer adds them for you. |
| `release_package_batch_template.csv` | An example list for the Batch tab. |
| `release_package_version.js` | The version number and what changed. The page reads it from the shared folder to offer updates. |
| `update_source.txt` | Where to look for updates when INSTALL.cmd is run from somewhere other than the shared update folder. Ships with examples only. |

## Install (once per PC)

1. Put the tool's files in a folder. For update offers, use a **shared update folder** that everyone can read: a network share (`\\server\share\...`) or a folder synced by OneDrive / SharePoint. If you use a synced folder, set it to **Always keep on this device**, so the update check never waits for a download.
2. Double-click **INSTALL.cmd** in that folder. Installing from the shared folder is what turns on update offers. (A copy unzipped somewhere else also works; it finds the folder through `update_source.txt`.)
   - It copies the tool into every Creo installation that has Creo.js.
   - Windows asks once for administrator rights, only for that copy. If the tool there is already up to date, it doesn't ask.
3. The installer then looks for your `config.pro`:
   - If it finds one, it asks: **Yes** to use it, **No** to pick a different file, **Cancel** to skip the mapkeys.
   - If it finds none, it opens a file browser. Pick the `config.pro` Creo loads at start-up, usually in Creo's start-in folder (for example `C:\Users\Public\Documents`).
4. It adds five mapkeys to that file:
   - **`rpk` (Release Package):** the Drawing tab, for the active drawing. Put it on the toolbar.
   - **`rpb` (Release Package (Batch)):** the Batch tab. Put it on the toolbar.
   - **`rps` (Release Package (STEP)):** the STEP files tab. Put it on the toolbar.
   - **`rpp` (RP: PDF):** the PDF export the tool uses. You can also run it on its own.
   - **`rpx` (RP: DXF):** the DXF export the tool uses. You can also run it on its own.

   How it changes the file:
   - A backup is saved next to it first: `config.pro.bak-ReleasePackage-<date>-<time>`.
   - The mapkeys sit between two marker lines (`RELEASE-PACKAGE-MAPKEYS BEGIN` and `RELEASE-PACKAGE-MAPKEYS END`). Nothing else in the file changes. Don't edit between the markers.
   - If an older Release Package block is there (v1.4.x), only that block is replaced.
   - The mapkeys point at the Creo folder the tool was installed into, so no path editing is needed.
5. A summary popup lists what was done. **Restart Creo** so it loads the mapkeys.
6. Add the toolbar buttons:
   1. Right-click the Quick Access Toolbar and choose **Customize Quick Access Toolbar**.
   2. Under **Choose commands from**, pick **Mapkeys**.
   3. Add **Release Package**, **Release Package (Batch)** and **Release Package (STEP)**.
7. Run the setup test: open the page (any of the three buttons), click **Test setup** at the bottom. A popup should list three checks marked OK.

## Updates

Each time the page opens, it checks the shared update folder it was installed from. When a newer version is there, a box at the top shows what's new:

- **Update now:** Windows asks for administrator permission (choose **Yes**), then a popup confirms the new version. Reload the page (or restart Creo, when the box says the mapkeys changed). Your `config.pro` choice from the first install is reused, and only the Release Package block in it changes.
- **Later:** hides the offer until tomorrow. On the Drawing tab, Later goes straight on and creates your package.

If the shared folder can't be reached, the check is skipped silently and the tool works as usual.

### Publishing an update (tool owner)

1. Unzip the new `Release_Package_v*.zip` into the shared update folder, replacing the files there.
2. Each user's page offers the new version the next time it opens (after the folder has synced, if it is a synced folder).

Give users read-only access to the folder, so only the tool owner can change it. If someone's copy is still mid-sync when they open the page, the update stops with "not all the same version"; they just try again a few minutes later.

## Drawing tab: one drawing

1. Open the drawing and make sure its window is the active one.
2. Press **Release Package**, or type `rpk`.
3. If the drawing uses more than one model, a dialog asks you to *select all the files you need STP files for*. All are ticked to start with. The same dialog asks for the revision when `DRAWING_REV` is empty.
4. Creo exports the files, then a Windows popup shows the ZIP name with a check mark per file type. Click **Yes** to open the folder. The Creo browser panel closes by itself.

Creo may look busy until you answer the popup. That is normal.

## Batch tab: many drawings

1. Press **Release Package (Batch)**, or type `rpb`. No drawing needs to be open.
2. Tick the drawings in the list. It shows every drawing in your Windchill workspace, your working folder and this Creo session.
   - Type in the filter to narrow the list. Several words narrow it further, for example `1001 main`.
   - `*` stands for any text in between: `*12p*30*` (or just `12p*30`) finds `BRKT-12P-STIFFENER-30`.
   - The tick box in the header selects everything shown.
   - **Selected** shows only the ticked drawings.
   - **Add from list** takes pasted names (one per line, a column copied from Excel works) or a CSV / Excel (.xlsx) file. A revision can follow a name after a comma or tab, for example `DWG-2001-COVER, B`, or come from a **Rev** column.
3. Each ticked drawing is read (a small spinner shows while it is). Then its row shows:
   - **Rev:** from your list, otherwise the drawing's `DRAWING_REV`. Type it if it's empty.
   - **STP:** for example `2 of 3`. Click it to choose which models get STEP files.
   - **Not found:** the drawing isn't in your workspace, working folder or search path. It is skipped.
4. Press one of the three buttons:
   - **Create packages:** a folder and ZIP per drawing, exactly like the Drawing tab. Every drawing needs a revision; empty ones are marked red.
   - **PDF only:** one PDF per drawing in `PDF_<date>`. No revision needed.
   - **STEP only:** the chosen models of each drawing in `STEP_<date>`. No windows are opened.
5. **Stop** finishes the current drawing and skips the rest. **Open folder** opens where the files went.

Drawings that were already open in a window are left open; the ones the batch opened are closed again.

## STEP files tab: parts and assemblies

1. Press **Release Package (STEP)**, or type `rps`.
2. Tick parts and assemblies in the list. **Parts** / **Assemblies** narrows the list by type; the filter, **Selected** and **Add from list** work as on the Batch tab (`.prt` / `.asm` endings in a list are fine).
3. Press **Create STEP files**. The files go to `STEP_<date>` in the working directory; a file with the same name there is replaced.

## How the package is named

- **Drawing number:** the drawing name. To keep only the number part of long names, set `DRAWING_NUMBER_RE` near the top of the page script (for example `/^DWG-\d{4}/i` turns `DWG-1001-BRACKET-MAIN` into `DWG-1001`).
- **Revision:** the drawing's `DRAWING_REV` parameter. If it is empty or missing, you type it; the Windchill revision is shown only as a hint, because it can differ from the drawing rev. On the Batch tab, a revision from your list wins.
- **Date:** today's date, as YYYY-MM-DD.

Running a package again on the same day replaces that day's folder and zip. PDF only and STEP files add to that day's `PDF_` / `STEP_` folder and replace files with the same name.

## Checks made for you

- A file Creo didn't create is marked with a red cross (popup: listed with a cross).
- A STEP export that failed in Creo is marked on the STP icon.
- If the DXF has fewer sheets than the drawing, the DXF icon gets the amber mark: "DXF - only 1 of 2 sheets exported".
- The `__out.log` files Creo writes for each export are deleted. Older logs in the folder are left alone.

## If something goes wrong

| What you see | What to do |
|---|---|
| "Make the drawing the active window, then retry" | Click into the drawing window, then press **Retry**. |
| "Can't reach Creo" | Press **Retry**. If it repeats, restart Creo. |
| "Choose a folder to save to" | Creo's working directory is a Windchill workspace, not a folder. Pick a real folder. **Change** next to *Saving to* picks another one any time. |
| A Save As or overwrite dialog stays open | Click OK. Then send the log (below) to the tool owner; Creo's dialogs may differ on this PC. |
| No popup after about a minute (Drawing tab) | Open `%TEMP%\ReleasePackage\last_run.log` and send it to the tool owner. |
| "The existing zip is open in another program" | Close the zip or folder in Explorer, then run again. |
| "The list wasn't read" | Paste the names into **Add from list** instead, and send the log to the tool owner. |
| Row says "Window didn't switch" | Close the other drawing windows (Window > Close), then run that drawing again. |
| Row says "Not found" | Add it to your workspace or working folder, or check the spelling in your list. |
| Row says "Timed out" or "Not confirmed" | Check the working folder and the log; the next drawing still runs. |
| Installer: "config.pro can't be changed" | The file is read-only or open in another program. Fix that and run INSTALL.cmd again. |
| Installer: "BEGIN line without an END line" (or similar) | The marker lines were edited. Restore a `config.pro.bak-ReleasePackage-*` backup or fix the lines, then run INSTALL.cmd again. |
| Installer: "already has its own mapkey named ..." | You have a personal mapkey with the same name. **Yes** uses the Release Package one; **No** leaves `config.pro` unchanged. |
| Update: "The update folder can't be reached" | Check that the shared update folder can be reached (network / VPN, or sync running), then press **Update now** again. |
| No update offers at all | Install from the shared update folder (see *Install*). The installer's summary shows the folder under "Updates - checked in". |
| Update: "not all the same version" | The shared folder is being updated. Try again in a few minutes. |
| Update: the box stays at "Updating" | Look for a Windows prompt behind Creo and choose **Yes**. If it was declined, press **Update now** again. |
| You skipped the mapkeys | Run INSTALL.cmd again, or paste `release_package_mapkey.pro` (BEGIN line to END line) at the end of `config.pro` and check its URLs match your Creo folder. |
