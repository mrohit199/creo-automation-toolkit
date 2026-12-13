! >>>>> RELEASE-PACKAGE-MAPKEYS BEGIN v1.14.0 >>>>> managed by the Release Package installer - do not edit between BEGIN and END
! INSTALL.cmd adds this block to your config.pro (or replaces an older one) and points the URLs
! at the Creo folder the tool is installed in. A later installer replaces only this block.
! To add it by hand instead: paste everything from the BEGIN line to the END line at the end of config.pro.
! rpa  Release Package (All)    One page with every tab (?all=1), on the tab used last. Put this one on the
!                               Quick Access Toolbar. Each tab shows its shortcut and can change it (v1.11.0).
! rpk  Release Package          Drawing tab for the ACTIVE drawing (?run=1 starts it).
! rpb  Release Package (Batch)  Batch tab (?batch=1): tick drawings in the workspace list (or add them from
!                               a pasted list / CSV / Excel), then Create packages, PDF only or STEP only.
! rps  Release Package (STEP)   STEP files tab (?step=1): tick parts / assemblies, then Create STEP files.
! rpt  Table Editor             Table Editor tab (?tbl=1): edit the tables of the active drawing like a spreadsheet.
! rpp  RP: PDF (all sheets)     The PDF export the page uses (File > Save As > PDF).
! rpx  RP: DXF (all sheets)     The DXF export the page uses: Publish > DXF, all sheets as layouts in one file,
!                               saved in the working directory.
! The page carries its own copies of rpp/rpx; keep them identical to the steps in release-package.html.
mapkey rpa @MAPKEY_NAMERelease Package (All): every tab on one page - Drawing, Batch, STEP, Table Editor;@MAPKEY_LABELRelease Package (All);\
mapkey(continued) ~ Select `main_dlg_cur` `PHTLeft.ProExplorerTab` 1 `PHTLeft.Folders`;\
mapkey(continued) ~ Activate `main_dlg_cur` `workspace_pb`;\
mapkey(continued) ~ FocusIn `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ Input `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html?all=1`;\
mapkey(continued) ~ Update `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html?all=1`;\
mapkey(continued) ~ Close `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ Activate `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ FocusOut `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;
mapkey rpk @MAPKEY_NAMERelease Package: PDF + DXF + STEP to ZIP for the active drawing;@MAPKEY_LABELRelease Package;\
mapkey(continued) ~ Select `main_dlg_cur` `PHTLeft.ProExplorerTab` 1 `PHTLeft.Folders`;\
mapkey(continued) ~ Activate `main_dlg_cur` `workspace_pb`;\
mapkey(continued) ~ FocusIn `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ Input `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html?run=1`;\
mapkey(continued) ~ Update `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html?run=1`;\
mapkey(continued) ~ Close `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ Activate `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ FocusOut `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;
mapkey rpb @MAPKEY_NAMERelease Package (Batch): packages, PDFs or STEP files for drawings picked from the workspace;@MAPKEY_LABELRelease Package (Batch);\
mapkey(continued) ~ Select `main_dlg_cur` `PHTLeft.ProExplorerTab` 1 `PHTLeft.Folders`;\
mapkey(continued) ~ Activate `main_dlg_cur` `workspace_pb`;\
mapkey(continued) ~ FocusIn `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ Input `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html?batch=1`;\
mapkey(continued) ~ Update `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html?batch=1`;\
mapkey(continued) ~ Close `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ Activate `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ FocusOut `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;
mapkey rps @MAPKEY_NAMERelease Package (STEP): STEP files of parts and assemblies picked from the workspace;@MAPKEY_LABELRelease Package (STEP);\
mapkey(continued) ~ Select `main_dlg_cur` `PHTLeft.ProExplorerTab` 1 `PHTLeft.Folders`;\
mapkey(continued) ~ Activate `main_dlg_cur` `workspace_pb`;\
mapkey(continued) ~ FocusIn `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ Input `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html?step=1`;\
mapkey(continued) ~ Update `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html?step=1`;\
mapkey(continued) ~ Close `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ Activate `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ FocusOut `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;
mapkey rpt @MAPKEY_NAMETable Editor: edit the tables of the active drawing like a spreadsheet;@MAPKEY_LABELTable Editor;\
mapkey(continued) ~ Select `main_dlg_cur` `PHTLeft.ProExplorerTab` 1 `PHTLeft.Folders`;\
mapkey(continued) ~ Activate `main_dlg_cur` `workspace_pb`;\
mapkey(continued) ~ FocusIn `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ Input `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html?tbl=1`;\
mapkey(continued) ~ Update `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT` `file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html?tbl=1`;\
mapkey(continued) ~ Close `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ Activate `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;\
mapkey(continued) ~ FocusOut `main_dlg_cur` `opt_EMBED_BROWSER_TB_SAB_LAYOUT`;
mapkey rpp @MAPKEY_NAMERelease Package: PDF of the active drawing (all sheets, mono, stroked fonts);@MAPKEY_LABELRP: PDF;\
mapkey(continued) ~ Close `main_dlg_cur` `appl_casc`;\
mapkey(continued) ~ Command `ProCmdModelSaveAs`;\
mapkey(continued) ~ Open `file_saveas` `type_option`;\
mapkey(continued) ~ Close `file_saveas` `type_option`;\
mapkey(continued) ~ Select `file_saveas` `type_option` 1 `db_617`;\
mapkey(continued) ~ Activate `file_saveas` `Current Dir`;\
mapkey(continued) ~ Activate `file_saveas` `OK`;\
mapkey(continued) ~ Activate `UI Message Dialog` `ok`;\
mapkey(continued) ~ Select `intf_profile` `pdf_export.pdf_sheets_choice` 1 `current`;\
mapkey(continued) ~ Select `intf_profile` `pdf_export.pdf_sheets_choice` 1 `all`;\
mapkey(continued) ~ Select `intf_profile` `pdf_export.pdf_color_depth` 1 `pdf_gray`;\
mapkey(continued) ~ Select `intf_profile` `pdf_export.pdf_color_depth` 1 `pdf_mono`;\
mapkey(continued) ~ Select `intf_profile` `pdf_export.PDFMainTab` 1 `pdf_export.PDFContent`;\
mapkey(continued) ~ Select `intf_profile` `pdf_export.pdf_font_stroke` 1 `pdf_stroke_all`;\
mapkey(continued) ~ Activate `intf_profile` `pdf_export.pdf_launch_viewer` 1;\
mapkey(continued) ~ Activate `intf_profile` `pdf_export.pdf_launch_viewer` 0;\
mapkey(continued) ~ Activate `intf_profile` `OkPshBtn`;\
mapkey(continued) ~ Activate `main_dlg_cur` `main_dlg_cur`;
mapkey rpx @MAPKEY_NAMERelease Package: DXF of the active drawing (all sheets as layouts in one file);@MAPKEY_LABELRP: DXF;\
mapkey(continued) ~ Close `main_dlg_cur` `appl_casc`;\
mapkey(continued) ~ Command `ProCmdExportPreview`;\
mapkey(continued) ~ Command `ProCmdDwgPubSetDeliverable`  `DXF`;\
mapkey(continued) ~ Command `ProCmdDwgPubSettings`;\
mapkey(continued) ~ Select `export_2d_dlg` `ExportOptions_Tab` 1 `Sheets_Layout`;\
mapkey(continued) ~ Select `export_2d_dlg` `SheetOpt_Group` 1 `all_paper`;\
mapkey(continued) ~ Activate `export_2d_dlg` `OK_Button`;\
mapkey(continued) ~ Command `ProCmdDwgPubExport`;\
mapkey(continued) ~ Activate `file_saveas` `Current Dir`;\
mapkey(continued) ~ Activate `file_saveas` `OK`;\
mapkey(continued) ~ Activate `UI Message Dialog` `ok`;\
mapkey(continued) ~ Command `ProCmdDwgPubCloseExportPvw`;
! <<<<< RELEASE-PACKAGE-MAPKEYS END <<<<<
