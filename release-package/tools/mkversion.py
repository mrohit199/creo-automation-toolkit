# Writes release_package_version.js (what the page reads from the shared folder) from CHANGES.
import json, sys
CHANGES = [
  {"version": "1.5.2", "date": "2026-10-28", "restart": False, "notes": [
    "Updates: the tool checks the shared Release Package folder and offers new versions with one click."]},
  {"version": "1.5.1", "date": "2026-10-28", "restart": False, "notes": [
    "Filter: * stands for any text, e.g. *12p*30* finds BRKT-12P-STIFFENER-30."]},
  {"version": "1.5.0", "date": "2026-10-27", "restart": True, "notes": [
    "Batch: PDF only and STEP only next to Create packages.",
    "New STEP files tab (mapkey rps) for parts and assemblies.",
    "Simpler look: file icons with check marks instead of sentences."]},
]
top = CHANGES[0]
data = {"version": top["version"], "date": top["date"], "changes": CHANGES}
js = ("// Release Package - published version and what changed. Read by the page from the shared update folder.\n"
      "// Ships inside every package; publishing = unzipping the package into the shared folder.\n"
      "window.__rp = window.__rp || {};\nwindow.__rp['latest'] = " + json.dumps(data, indent=1) + ";\n")
open(sys.argv[1], 'w', newline='\r\n').write(js)
print(top["version"])
