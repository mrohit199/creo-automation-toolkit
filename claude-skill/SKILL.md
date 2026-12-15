---
name: "creo-js-automation"
description: "Write, fix or extend Creo.js tools that automate PTC Creo Parametric (batch STEP/PDF/DXF export, workspace and drawing lists, reading and editing drawing tables, window handling, RunMacro with @SYSTEM steps, the tool's HTML page). Use whenever the user asks to automate something in Creo, build or change a Creo tool, batch-export models or drawings, or debug a Creo.js error or a stuck export. Start from the Release Package tool's code (github.com/mrohit199/creo-automation-toolkit, folder release-package)."
---

# Creo.js automation

## What Creo.js is
PTC's modern JS API for Creo Parametric's object model (`pfcSession`, `pfcModel`, `pfcExport`, etc.), with the same class and method names as J-Link / Creo Object TOOLKIT Java. It is loaded through a local `creojs.js` bridge script placed in the same folder as your HTML tool, and runs inside Creo's own embedded Chromium browser (Creo 9.0+). It needs no ActiveX, no external Java process and no separate HTTP bridge. Only use J-Link's auxiliary-app pattern (a compiled Java app + registry .dat file + embedded HTTP server) if Creo.js genuinely isn't available.

Do NOT use classic Web.Link (`pfcCreate("MpfcCOMGlobal")`, IE ActiveX). It fails on Creo 9.0+'s Chromium-based embedded browser (`pfcXNotConnectedToProE` / object-creation failure).

On a typical install (here Creo 10.0.8.0), tools live in
`C:\Program Files\PTC\Creo 10.0.8.0\Common Files\apps\creojs\creojsweb\` next to `creojs.js`. Writing there needs admin rights. An installer that copies the page there and adds mapkeys to `config.pro` is in the Release Package repo (`install.ps1`).

## Reference code: start from Release Package
The Release Package tool (v1.5.2, 2026-10-28; now v1.14.0) is the working, tested reference for everything below. Its full source is at github.com/mrohit199/creo-automation-toolkit under `release-package/src/` (`release-package.html`, `release_package.ps1`, `install.ps1`, `release_package_mapkey.pro`, `release_package_version.js`), with a user guide in `docs/` and test helpers in `tools/`. **For a new Creo tool, read and copy from those files instead of rebuilding**: the bridge start-up, `psCall`, `loadData`/`pollData`, the macro constants, the list component and the installer are all reusable as-is.

## File structure
A Creo.js tool is a single HTML file with two script contexts:
- `<script src="creojs.js">` in `<head>` initializes the bridge. It must sit in the same folder as the HTML file.
- `<script type="text/creojs">` is the ONLY place code can call `pfcSession`/`pfcModel`/export APIs. Define your automation functions here; plain browser JS can then call them as `CreoJS.<fnName>(...)`, which returns a Promise. Return plain JSON-able objects. Write ES5 here (`var`, no arrow functions) to be safe.
- A plain `<script>` at the bottom holds ordinary browser JS (ES2017 is fine: arrow functions, async/await): DOM wiring that calls the `text/creojs` functions via `CreoJS.*` and updates the UI.
- Open the page with a query string to pick a mode (`?run=1` autostart, `?batch=1`, `?step=1`); one mapkey per mode.

## The bridge is not ready at page load (proven)
Calling `CreoJS.*` the moment the page loads can leave the Promise **pending forever**, with no error. The fix is:
1. Start after `window.load`.
2. Define a trivial `ping()` in the creojs block and poll it every 500 ms, with a 3 s timeout per try and about 20 s overall.
3. Only then make the real calls.

Wrap every call in `Promise.race` with a timeout and show a Retry button. Never leave a spinner with no timeout.

## Session setup (always do this first)
```js
function getSession() {
  // Compatibility must be set once before any session call. Must be the
  // real enum object, not a bare string -- a string throws
  // "unable to convert non-OTK object to enum pfcCreoCompatibility".
  return pfcGetCurrentSessionWithCompatibility(pfcCreoCompatibility.C3Compatible);
}
```

## Reading the active drawing (proven)
- `session.CurrentModel` is the model in the active window, even while the user clicks in the browser panel. Check `.Type === pfcModelType.MDL_DRAWING`.
- `drawing.ListModels()` returns the models placed on the drawing (top level). Sequences may be arrays or Count/Item collections, so convert defensively (`toArray`: array, `.length`, or `.Count` + `.Item(i)`).
- `model.InstanceName` is the name to use for output files. For family-table instances, `model.FileName` looks like `inst<generic>.prt`; don't build file names from it. Key models by `FileName || InstanceName` lowercased.
- `drawing.NumberOfSheets` gives the sheet count.
- `model.GetParam(name).Value` reads a parameter. Check `.discr` against `pfcParamValueType.PARAM_STRING` etc., then read `StringValue`, `IntValue` or `DoubleValue`; treat empty, `-` and `*` as unset. If your drawings carry their own revision parameter (for example **`DRAWING_REV`**), use it rather than a Windchill attribute. Windchill's `PTC_WM_REVISION` / `PTC_WM_VERSION` ("B.3") can differ from it: show them only as a hint and ask when `DRAWING_REV` is empty.

## Listing what's in the workspace (in use since v1.4.5)
Merge three sources, each in its own try/catch, and report a count or error per source:
1. **Windchill workspace:** `session.GetActiveServer()` → `Alias` and `ActiveWorkspace` (properties, or the `GetAlias()` / `GetActiveWorkspace()` getters), then `session.ListFiles("*.drw", pfcFileListOpt.FILE_LIST_LATEST, "wtws://<alias>/<workspace>")`. Use `*.prt` and `*.asm` for parts and assemblies.
2. **Working folder:** the same `ListFiles` on `session.GetCurrentDirectory()`.
3. **In session:** `session.ListModelsByType(pfcModelType.MDL_DRAWING)` (or `MDL_PART` / `MDL_ASSEMBLY`), falling back to `ListModels()` filtered by `.Type`.

Names = the basename without the extension and version suffix (`.drw.3`), upper case, de-duplicated per name + type. In Release Package this is `listWorkspace(kind)` with kind `drw` or `solid`.

## Model resolution pattern
Try the already-open model first, then retrieve it. Parts and assemblies can be retrieved windowless via `session.RetrieveModel(descriptor)` and exported without a window. Drawings CANNOT be exported that way: PDF export of a drawing requires an active displayed window, or you get `pfcExceptions::XToolkitNotDisplayed`. Use `session.OpenFile(descriptor)` for drawings, which opens or reuses a window, displays it, and returns a window handle (`win.Model` gives the model).

```js
var m = null;
try { m = s.GetModel(name, pfcModelType.MDL_PART); } catch (e) {}          // already in session?
if (!m) m = s.RetrieveModel(pfcModelDescriptor.Create(pfcModelType.MDL_PART, name, ""));   // workspace / folder, no window
// drawings for PDF / DXF:
var win = s.OpenFile(pfcModelDescriptor.Create(pfcModelType.MDL_DRAWING, name, ""));      // needs a window
```
For a name of unknown type (a pasted list), try part first, then assembly. Reading a drawing to list its models (`findDrawing` + `ListModels`) needs no window either; only the PDF/DXF macros do.

## STEP export — the direct API works fine (proven, about 0.2 s per part)
```js
var flags = pfcGeometryFlags.Create();
flags.AsSolids = true;
var instr = pfcSTEP3DExportInstructions.Create(
  pfcAssemblyConfiguration.EXPORT_ASM_SINGLE_FILE,   // assemblies; fall back to EXPORT_ASM_FLAT_FILE if it throws. Parts: FLAT_FILE
  flags);
model.Export(name.toLowerCase() + ".stp", instr);   // writes into the working directory
```
Re-exporting to an existing filename works fine via the direct API. For release packages an assembly is usually wanted as ONE STEP file (no separate sub-part files). Creo also writes a `<name>__out.log.N` file next to every export; clean those up afterwards.

**STEP content = solids only, no quilts (Release Package v1.14.0, confirmed in Creo 2026-12-07).** Since Creo 5, `pfcGeometryFlags` / `pfcSTEP3DExportInstructions` are deprecated and **ignored**: the export follows the session's STEP export profile, and Creo's default profile includes quilts, datums and hidden items. Setting `AsSolids = true` alone did nothing. Fix: load a profile before the first STEP export.
```js
// Creo side. path = full Windows path of a .dep_step file
getSession().ExportProfileLoad(path);   // then model.Export(...) as above
```
- The `.dep_step` is saved from Creo, never hand-written: File > Save As > Save a Copy > Type STEP > Options, set the ticks, then the Save profile icon. For solids only: Quilts, Datums, Annotations, Hidden entities, Parameters and Construction bodies off, Solids on. Release Package ships it as `release_package_step.dep_step` next to the page in creojsweb, and the installer copies it there.
- Load it once per page (cache the result). If loading fails, warn once that the files may contain quilts, and still export.
- The loaded profile stays active in the session, including for interactive File > Save As > STEP, until Creo restarts. Tell users.
- A saved profile's `PTC_HEADER` holds the PC host name and user name. Blank them before sharing the file.
- `model.ExportIntf3D(nameWithoutExtension, pfcExportType…)` is the newer call. Its ProfileFile argument is "reserved" (unused), so the profile still comes from `ExportProfileLoad`.

## DXF export — only the Publish route gets every sheet (in use since v1.4.4)
Two routes write **only the current sheet**, without any error:
- **The direct API:** `drawing.Export(name + ".dxf", pfcDXFExportInstructions.Create())`.
- **Save As DXF:** `ProCmdModelSaveAs` + `db_137`. It writes `<drw>_1.dxf` with layouts `Model` + `Layout1` and only the "SHEET 1 OF 2" text.

Use the **Publish** route instead (macro below):
- `ProCmdDwgPubSetDeliverable DXF` + `SheetOpt_Group = all_paper` gives one DXF with one paper-space layout per sheet, named `<DRW>_1_<n>`.
- Simple viewers show only the first layout. AutoCAD/TrueView show them as tabs.

To verify a DXF's sheets, find `AcDbLayout` followed by group code `1` and the layout name (regex `(?m)^AcDbLayout\r?\n\s*1\r?\n([^\r\n]+)`), ignoring `Model` and `Layout1`. Compare that count with `drawing.NumberOfSheets`.

## PDF export — DO NOT use the direct API for repeat exports
`model.Export(outFile, pfcPDFExportInstructions.Create())` looks like the obvious approach and works on a brand-new filename. But it **silently fails (0 KB file) when re-exporting to a filename that already exists**, regardless of window state, activation or export options (including explicitly setting `PDFOPT_LAUNCH_VIEWER` false via `pfcPDFOption`).

This was debugged extensively and isolated as the root cause: Creo's native Save/Export machinery shows a hidden "file already exists, overwrite?" confirmation dialog that the Toolkit-level `ProPDFExport` API has no way to answer, so the export silently stalls. Ballooning elapsed times (12-28 s vs about 1.5-2.5 s on fresh filenames) are a symptom of this, not file sync software or anything else environmental.

### The fix: replay a recorded mapkey via RunMacro()
`pfcBaseSession.RunMacro()` (Creo.js guide p.59) replays a macro string equivalent to a Creo Parametric mapkey. It drives Creo's native menu and dialog commands the same way a person clicking through them would, and it handles the overwrite dialog because the macro explicitly clicks through it. Record the flow once as a mapkey to get the widget names.

To get a working macro string: have the user record a mapkey in Creo (Tools > Options > mapkey recorder), doing the flow by hand once, including clicking OK/overwrite on any prompts. They paste the raw `config.pro` text. Clean it by stripping:
- the `mapkey`/`mapkey(continued)` line prefixes
- backslash line continuations
- the `@MAPKEY_NAME...;@MAPKEY_LABEL...;` header

What remains is the replayable `~ ...;` body. The key line is `` ~ Activate `UI Message Dialog` `ok`; `` right after Save As OK: it is the overwrite click that fixes the bug. A `@SYSTEM` "prepare" step that creates an empty `<drawing>.pdf` placeholder first makes that prompt always appear; the finish step deletes placeholders that are still empty.

**A new recording that captures one extra setting may take a different command path** (for example Publish/Export Preview instead of Save As). Don't swap a proven macro for a whole new recording. Check whether both hit the same options dialog (`intf_profile`/`pdf_export.*`, `export_2d_dlg`) and splice in just the new widget's lines.

Proven PDF body (Save As → PDF, overwrite OK, all sheets, mono, stroke all fonts, no viewer):
```
~ Close `main_dlg_cur` `appl_casc`;~ Command `ProCmdModelSaveAs` ;~ Open `file_saveas` `type_option`;~ Close `file_saveas` `type_option`;~ Select `file_saveas` `type_option` 1 `db_617`;~ Activate `file_saveas` `Current Dir`;~ Activate `file_saveas` `OK`;~ Activate `UI Message Dialog` `ok`;~ Select `intf_profile` `pdf_export.pdf_sheets_choice` 1 `current`;~ Select `intf_profile` `pdf_export.pdf_sheets_choice` 1 `all`;~ Select `intf_profile` `pdf_export.pdf_color_depth` 1 `pdf_gray`;~ Select `intf_profile` `pdf_export.pdf_color_depth` 1 `pdf_mono`;~ Select `intf_profile` `pdf_export.PDFMainTab` 1 `pdf_export.PDFContent`;~ Select `intf_profile` `pdf_export.pdf_font_stroke` 1 `pdf_stroke_all`;~ Activate `intf_profile` `pdf_export.pdf_launch_viewer` 1;~ Activate `intf_profile` `pdf_export.pdf_launch_viewer` 0;~ Activate `intf_profile` `OkPshBtn`;~ Activate `main_dlg_cur` `main_dlg_cur`;
```
DXF body: Publish → DXF, all sheets as layouts in one file (recorded 2026-10-23, folder clicks replaced by `Current Dir`, preview-close step added):
```
~ Close `main_dlg_cur` `appl_casc`;~ Command `ProCmdExportPreview` ;~ Command `ProCmdDwgPubSetDeliverable`  `DXF`;~ Command `ProCmdDwgPubSettings` ;~ Select `export_2d_dlg` `ExportOptions_Tab` 1 `Sheets_Layout`;~ Select `export_2d_dlg` `SheetOpt_Group` 1 `all_paper`;~ Activate `export_2d_dlg` `OK_Button`;~ Command `ProCmdDwgPubExport` ;~ Activate `file_saveas` `Current Dir`;~ Activate `file_saveas` `OK`;~ Activate `UI Message Dialog` `ok`;~ Command `ProCmdDwgPubCloseExportPvw`;
```
The macros take no output filename: Save As and Publish use the active drawing's name (`fileBase` = `FileName` without `.drw`, lowercase). Whichever window is active determines the output name.

### Window handling around RunMacro()
`RunMacro()` returns as soon as the macro is queued; Creo plays it afterwards. So:
- Never run JS clean-up straight after it; that races the macro.
- Put everything that must follow, in order, in the **same macro string**: window close (`` ~ Command `ProCmdWinCloseGroup`; ``), `@SYSTEM` steps, and collapsing the browser (`` ~ Activate `main_dlg_cur` `EMBED_BROWSER Close`; ``).
- Close only windows your tool opened; leave the user's own drawing open.

Make sure the target drawing is the **active** window before queueing the macro, because the macros export whatever window is active.
- **Creo switches windows only after your Creo.js call returns** (proven 2026-10-23). After `OpenFile` + activate, `session.CurrentModel` inside the same call still shows the previous window.
- So check from the page with separate `CreoJS` calls: poll a small `activeDrawingIs(name, reactivate)` every 500 ms for up to about 8 s, re-activating every 2 s. Check again right before queueing the macro.
```js
// creojs side: try every way to bring a window forward; the switch happens after return.
function activateWindowHandle(win) {
  if (!win) return "";
  var s = getSession(), used = [];
  try { if (typeof win.Activate === "function") { win.Activate(); used.push("win.Activate"); } } catch (e) {}
  try { if (typeof s.SetCurrentWindow === "function") { s.SetCurrentWindow(win); used.push("SetCurrentWindow"); } } catch (e) {}
  try { s.CurrentWindow = win; used.push("CurrentWindow="); } catch (e) {}
  return used.join(",");
}
```
- To know a batch window has closed, count `session.ListWindows()` before and after.

## Running OS work from Creo: @SYSTEM inside the macro (proven)
Creo.js has no file-system API (no rename, zip, delete or folder creation). Put `@SYSTEM<command>;` steps inside the queued macro instead. They run in order with the other macro steps, and Creo waits for the command to exit (a script that shows a popup holds Creo until it's answered; launch long work detached with `Start-Process`).
- **Use forward slashes in every path.** Creo's macro player mangles backslashes. With `\` paths, PowerShell started and immediately died on a broken path, which shows up only as a console flash. The script converts `/` back to `\` on arrival.
- A value may not contain `;` (it ends the macro action), `"` or a backtick. Reject such values in the page before queueing.
- Run PowerShell as
  `powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command "& ([scriptblock]::Create([IO.File]::ReadAllText('C:/…/x.ps1'))) -Mode Finish -WorkDir 'C:/…'"`.
  Running the script text this way means execution policy can't block it. Keep the `.ps1` plain ASCII (build non-ASCII popup glyphs with `[char]0x2713` etc.).
- A macro can be just `@SYSTEM…;` with no UI steps: that's how the page runs helper modes (read a CSV, move files, open Explorer, clean up).
- Release Package's `psCall(mode, args)` builds these strings; copy it.

## Passing results back to the page: JS data files (proven)
The page can't read files, but it can load a script. Have the PowerShell step write `window.__rp = window.__rp || {}; window.__rp['<token>'] = <json>;` to a file (for example `<working dir>\~rp_batch_<token>.js`). The page adds `<script src="file:///…?t=<now>">` and polls until `window.__rp[token]` exists (`loadData` / `pollData` in Release Package; resolve on both `onload` and `onerror`, 5 s cap per try). The same trick reads any JSON-ish file on disk or on a synced/UNC folder (settings, version info). PowerShell 5.1 may serialise arrays as `{value:[…]}`, so normalise with an `asArray` helper. Delete the helper files at the end of a run.

## Drawing tables: read, write, insert, delete (proven on Creo 10, 2026-12-02; Table Editor tab in Release Package v1.10+)
Used for an Excel-style table editor page (pick a table, edit cells in a grid, write back).
- **Find a table:** `drawing.ListTables()` returns them; `table.Id` identifies one. To let the user pick one in the drawing: `session.Select(pfcSelectionOptions.Create("dwg_table"), null)`. The result's `SelItem` is `ITEM_TABLE` with the same `Id`.
- **Cells are 1-based:** `pfcTableCell.Create(row, col)`. `table.GetRowCount()` / `GetColumnCount()` give the size.
- **Read:** `table.GetText(cell, pfcParamMode.DWGTABLE_NORMAL)` returns the displayed lines. `DWGTABLE_FULL` returns the stored text as `{0:...}{1:...}` segments (shows `&param` references).
- **An empty cell throws** `XToolkitGeneralError in ProDwgtableCelltextGet`. Catch it and read the cell as `""`.
- **Write:** `table.SetText(cell, ["line 1", "line 2"])` takes a plain JS array; `[""]` clears a cell. Call `table.Display()` afterwards to repaint. 80+ cells were written this way with no failures.
- **Rows and columns:** `InsertRow(height, afterRow, repaint)` / `InsertColumn(width, afterCol, repaint)`, where after = 0 inserts at the start. `DeleteRow(i, repaint)` / `DeleteColumn(i, repaint)`.
- **`GetRowSize(segment, i)` / `GetColumnSize(segment, i)` are 0-based** (unlike cells; the last 1-based index returns 0). Pass the result straight back as the size for a new row or column that should match.
- **Merged cells can't be detected.** A cell hidden under a merge answers exactly like an empty cell (no text, `GetCellNote` null, `IsCommentCell` false). `MergeRegion` / `SubdivideRegion` exist but nothing reads merges back. **Text written into a covered cell shows on top of the merge**, so protect likely title rows: rows whose first cell has text and all other cells are empty.
- **Special symbols** are stored as `\u0001<c>\u0002` (for example `\u0001^\u0002` is Ω). Show a readable glyph in the UI and convert it back on write, or round-trip unknown codes unchanged.
- `table.GetInfo(0)` gives NumberOfRows, NumberOfColumns, CharHeight, CharWidth, Origin, Outline, Rotation. Other useful members: `GetSegmentCount`, `GetSegmentSheet(seg)` (tables split across sheets), `CheckIfIsFromFormat` (title-block tables belong to the format), `GetCellNote`, `MoveSegment`, `Erase`.
- Not supported by this approach: repeat-region (BOM) tables, whose rows Creo generates.
- After deleting rows, the old text can stay on screen: `table.Erase()` before changing the structure, `table.Display()` + `session.CurrentWindow.Repaint()` after.
- On locked-down PCs, antivirus (AMSI) can block PowerShell that base64-decodes and gunzips a file: write helper files as plain text.
- Creo's browser has no ActiveX, so a real Excel window can't be embedded. For Excel editing, round-trip through an `.xlsx` file instead.
- UI tips that worked: range select (drag, Shift, row/column headers), copy/paste in Excel's tab-separated format, F2 / double-click to edit, Alt+Enter for a new line in a cell, highlight unwritten cells, Ctrl+S writes, Ctrl+Z undoes. Avoid `confirm()` dialogs in Creo's browser; block the action with a message instead.

## Rev tables, draft stamps, notes and drawing parameters (proven on Creo 10, 2026-12-04)
- A **rev table that comes with the drawing format** still takes `InsertRow` / `DeleteRow`. Check the column order: in a table whose origin is top-right (compare `GetInfo(0).Origin` with `.Outline`), columns are numbered **right to left**. Find columns by header text (REV, ZONE, DESCRIPTION, DATE, ...), never by index.
- **`InsertRow(height)` is NOT in drawing units**: `InsertRow(1)` gave 5.808 units in one run and 6.485 in another. Insert, read the real height with `GetRowSize`, then delete and re-insert at `want / measured`. Keep the factor for the session.
- **Text fit**: about `floor(column width / 2.8) - 2` characters per line (43 for a 127.374-wide column). Column width can't be changed through Creo.js, so wrap words and hard-break any word longer than a line.
- **Parameters**: set with `p.Value = pfcCreateStringParamValue(v)` and read it back. Never write an empty value to a key parameter such as the revision: refuse it.
- **Draft stamp symbol**: moving it off the sheet, `Delete()` and creating one all work. Create: `var ins = pfcDetailSymbolInstInstructions.Create(def); var lead = pfcDetailLeaders.Create(); lead.ItemAttachment = pfcFreeAttachment.Create(point); ins.InstAttachment = lead; drawing.CreateDetailItem(ins)`. Get `def` from an existing instance's definition or `drawing.RetrieveSymbolDefinition(name, ...)`.
- **New free note**: copy an existing free note's `GetInstructions(true)`, change its text lines, `CreateDetailItem`, then justify and position it.
- Take a backup (rows, row heights, params, symbol and note positions) before editing so a Restore can put everything back.

## Windchill check-out / check-in from Creo.js (proven 2026-12-04)
- `srv = session.GetActiveServer()`; `srv.Alias`, `srv.ActiveWorkspace`.
- **Check out**: `srv.CheckoutObjects(model, null, true, null)`. The 3rd argument `true` checks out; `false` only downloads. `srv.UndoCheckout(model)` works.
- **Check in**: `srv.CheckinObjects(model, opts)` (`pfcCheckinOptions.Create()`, `KeepCheckedout = false`) does NOT save: `model.Save()` first. Right after a Save it fails with "documents are in transient state. Try again later" (Creo's background save): retry every 5 s for about a minute, driven from the page (one Creo.js call per try).
- **No check-in comment** exists in Creo.js. When a comment is wanted: save, `srv.UploadObjects(model)`, copy the comment to the clipboard, then `RunMacro("~ Command `ProCmdMdlTreeWfChkInDet`;")` to open Creo's Custom Check In; the user pastes and clicks Finish, then the tool verifies.
- **Status** by workspace + file name, without opening the model: `IsObjectCheckedOut(ws, "name.drw")`, `IsObjectModified(ws, file)`, `IsServerObjectModified(ws, file)`.
- Open a workspace drawing that isn't in session with `RetrieveModel` before reading it. Test check-ins only on drawings being released anyway.

## Following what the user does in Creo, live (proven on Creo 10, 2026-12-07)
- **Model type**: a page polling `session.CurrentModel.Type` every 0.4 s works. A page served by a local helper (`http://127.0.0.1:<port>/...`) can be opened by a mapkey that types the URL into the browser address field: `~ Input `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `<url>`;` then `~ Update` and `~ Activate` on the same widget.
- **Selection: `CurrentSelectionBuffer.Contents` came back EMPTY** for surface, edge and model-tree picks. Read the trail file instead (`trail.txt.N` in the home folder, newest by mtime): every pick is `@SEL_REC ...` followed by one `!` line, e.g. `!Surf:F11(EXTRUDE_4)`, `!Edge:F78(ROUND_56)`, `!C:F32(DATUM PLANE)`, `!F72(SKETCH_3)` (feature), `!d1875:F4(...)` (dimension); in drawings `!Cell:Table`, `!View:Front`, `!ID434(NOTE)`. Model-tree picks are NOT `@SEL_REC`: `~ Select `main_dlg_cur` `PHTLeft.AssyTree` ...`.
- **Open tool**: `!ODUI session starting: ... Feature title : Extrude` and `!ODUI session finished.`; they nest (Sketch inside Extrude), so keep a stack.
- **Two Creo sessions** write two trail files that take turns being newest: keep read position and state per file.
- **RunMacro can drive an open feature dashboard** (Flip and Depth on a live Extrude worked): Done `dashInst0.Done`, Cancel `dashInst0.Quit`; Extrude `maindashInst0.flip_pb`, depth `def_depth1_ip`; Round radius `cir_rad_list`. Only ever insert a value that is a plain number: a `;` would add commands to the macro.
- **Command names that aren't obvious**: `ProCmdNmdTool` is **Measure**. Sketch `ProCmdDatumSketCurve`, Round `ProCmdRound`, Chamfer `ProCmdChamferEdge`, Mirror `ProCmdFtMirror`, Edit dims `ProCmdEditModify`, Sketch Done / Quit `ProCmdSketDone` / `ProCmdSketQuit`.
- To find any widget or command name, mine the trail files (`~ Command` and `~ Activate|Input|Update` lines per tool session) before recording a mapkey.
- When the Creo.js block and the page script are evaluated in one global scope (an off-Creo shim), duplicate top-level names clash (`var X` vs `const X`): give page globals their own names.

## Working directory
```js
session.GetCurrentDirectory();   // e.g. "C:\\Users\\Public\\Documents\\" (trailing slash)
session.ChangeDirectory(path); // throws on invalid path -- catch and report
session.UISelectDirectory(pfcDirectorySelectionOptions.Create()); // native folder-browse dialog; throws pfcXToolkitMsgUserQuit on cancel -- treat as normal cancellation
```
In a Windchill workspace the "directory" may not be a real path (`wtws://…`). Check for `X:\` or `\\server\` before writing files, and offer a folder picker.

## File dialogs (proven 2026-10-23)
- `session.UIOpenFile(pfcFileOpenOptions.Create("*.csv,*.xlsx,*.txt"))` opens Creo's own file dialog. Set `DefaultPath` to the working directory.
- Cancel throws an exception whose text does NOT contain "quit"/"cancel" (likely `XToolkitUserAbort`). Treat any exception after the dialog was on screen (more than about 1.5 s) as Cancel, and never re-open a dialog in a retry loop. A user saw it come back three times.
- Don't open a dialog automatically on page load. Offer it as a button next to a simpler path, such as pasting names.
- Reading `.xlsx` needs no Excel: unzip it in PowerShell (`System.IO.Compression`) and read `xl/sharedStrings.xml` + the first worksheet. Detect a header row only by whole header words (`Drawing`, `Part Number`, `Rev`), never by prefix, or a first row like `PART-123` is dropped.

## Batch work over many models
- Run Creo work SEQUENTIALLY (await each call); Creo is one UI session and can't handle concurrent macro or export calls.
- Read every selected item first, without opening windows, so all questions (revision, which models) are asked up front.
- For drawings exported by macro: open → wait until active → API work → check active again → macro (… + close window if the batch opened it) → wait for the result file (fallback: the window count dropped back) → cool down about 3 s. Creo has a 20-window cap and crashed with no idle time.
- Show progress per row as it happens; a Stop button finishes the current item and skips the rest.
- Output folders: one folder + ZIP per package (`<DWG#>_REV_<rev>_<YYYY-MM-DD>`), or shared dated folders for single-type runs (`PDF_<date>`, `STEP_<date>`); all names UPPER CASE, extension included.

## Page UI conventions that worked well (v1.5)
- Simple and sleek; show only what the user needs. Results as small file icons (STP / PDF / DXF / ZIP) with a corner mark (check / ! / cross / spinner), details in the tooltip, never sentences like "successfully created". No "copy summary" buttons.
- Tabs for modes; a list with checkboxes is the main input (workspace list), with a filter, a "Selected" toggle and "Add from list" (paste a column from Excel, or import CSV/XLSX). Ticking a row reads it lazily in the background.
- Filter: several words must all match; `*` = any text (none or more characters), matched anywhere in the name, so `*12p*30*` and `12p*30` both find `BRKT-12P-STIFFENER-30`. Escape other regex characters.
- Action buttons side by side in a sticky bar (for example Create packages | PDF only | STEP only); require extra input (revision) only for the action that needs it, and mark the missing fields when that action is pressed.
- Popovers inside a scrolling table: `position: fixed`, placed from the button's `getBoundingClientRect()`, closed on scroll.
- Use the user's own wording for prompts (for example "Select all the files you need STP files for").
- Fonts available in Creo's browser on Windows: Segoe UI, Bahnschrift (good for labels/headings). No web fonts.

## Testing outside Creo (cloud workspace)
- Fake the bridge: define `window.CreoJS` with async functions returning the shapes the creojs block returns, and have the fake `queueMacro` parse `-Mode` / `-Token` from the macro and set `window.__rp[token]` (see `tools/fake-creojs.js` in the Release Package repo). Load the page with Playwright (`page.addInitScript(fake)`, `file://` URL) for screenshots and clicks, or jsdom for logic.
- Run the real `.ps1` with PowerShell 7 for Linux (`powershell-7.4.6-linux-x64.tar.gz` from the PowerShell GitHub releases), with `Show-Popup` / `Ask` patched to log to a file. Linux paths use `/`: write path comparisons that ignore slash style.
- Regression for macro tools: dump the exact macro string the page queues and diff it against the last good version (normalise today's date and the start time).

## Debugging methodology worth reusing
- When an export or API call works once but fails on repeat use, or fails intermittently, isolate variables one at a time rather than guessing: window open vs closed, active vs inactive, fresh filename vs existing filename, sync software running vs not. Ruling out four plausible-sounding theories is what surfaced the real cause (a hidden, unanswerable confirmation dialog).
- When a run "does nothing", list the working folder: file timestamps and sizes show which steps ran. Log every script step to `%TEMP%\<Tool>\last_run.log`.
- Creo's `__out.log` files show exactly what an export wrote (entity counts per layer and block). Comparing two of them found the DXF current-sheet-only bug.
- Build automatic output checks into the tool and believe them. The Release Package popup's "DXF - only 1 of 2 sheets" warning was right for two versions before anyone looked inside the file. Check the actual file contents (layout names, "SHEET n OF m" text), not just the file size or name.

## Getting more detail
The Creo.js User's Guide ships with Creo (PTC documentation). The user can supply API reference pages, or record mapkeys for any dialog that isn't catalogued yet. Ask for those rather than guessing widget names.