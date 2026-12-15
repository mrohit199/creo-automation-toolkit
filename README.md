# Creo Automation Toolkit

**Tools that take the repetitive clicking out of PTC Creo Parametric.** Each one started as a real, daily annoyance in mechanical design work: releasing drawings, exporting files, and reaching the right command fast. They are built with **Creo.js** (the JavaScript API that runs inside Creo's own browser), plus small PowerShell and Python helpers.

🌐 **Portfolio site:** https://mrohit199.github.io/creo-automation-toolkit/

![Release Package batch tab running in Creo](release-package/docs/batch.png)

## The tools

| Tool | What it does | |
| --- | --- | --- |
| [**Release Package**](release-package/) | One click turns a drawing into a complete release package: PDF + DXF (all sheets) + STEP, named, foldered and zipped. Batch mode does dozens of drawings at once, checks its own output, and updates itself for the whole team. Replaces 5 to 10 minutes of manual export work per drawing. | Code |
| [**Creo Keys**](creo-keys/) | Mode-aware left-hand shortcuts. The same short key does the right job in each Creo mode (drawing, part, assembly, sketch), so the right hand never leaves the mouse. Creo has no per-mode shortcuts, so a small helper swaps them live. | Code |
| [**Creo.js skill**](claude-skill/) | A field guide to automating Creo with Creo.js: what works, what silently fails, and patterns to copy. Written as a Claude "skill" so an AI assistant can build Creo tools with it, and readable by any engineer. | Code |
| [**Creo Pad**](showcase/creo-pad.md) | A phone becomes a Bluetooth shortcut pad whose buttons change with what you're doing in Creo. | Write-up |

## How a Creo.js tool works

```mermaid
flowchart LR
    K[Mapkey in Creo] --> P[HTML page in<br/>Creo's browser]
    P -- "Creo.js API" --> C[(Creo session:<br/>models, drawings,<br/>tables, Windchill)]
    P -- "RunMacro: recorded<br/>Creo steps" --> C
    P -- "@SYSTEM step" --> S[PowerShell / Python<br/>helper]
    S -- "writes a small .js<br/>result file" --> P
```

- The page is plain HTML and JavaScript. A `text/creojs` script block talks to Creo through the API.
- Where the API falls short (some exports, dialogs), the page replays recorded Creo steps with `RunMacro`.
- Creo.js can't touch files, so file work runs as a helper script, and results come back as small data files the page loads.
- Every tool is tested outside Creo with a fake Creo.js bridge, so the page runs in a normal browser and in automated tests.

Hard-won lessons (silent 0 KB PDFs, single-sheet DXFs, STEP export profiles, table repaints, the bridge not being ready at page load) are written up in the [Creo.js skill](claude-skill/SKILL.md).

## Tech stack

- **PTC Creo Parametric** 9/10, **Creo.js**, mapkeys and `config.pro`, trail files
- **JavaScript / HTML / CSS** for the in-Creo pages
- **PowerShell** for file work, installers and team updates; **Python** (standard library) for helpers
- **Windchill** workspace and REST APIs
- **Playwright** and a fake Creo.js bridge for off-Creo testing
- **Claude** (AI pair programming) for design, code and the Creo.js skill

## Repository layout

```
release-package/   Release Package tool (src/, docs/, tools/)
creo-keys/         Creo Keys helper, Creo page and key layout
claude-skill/      Creo.js automation skill (SKILL.md)
showcase/          write-up of the Creo Pad experiment
docs/              the portfolio website (GitHub Pages)
```

## License

MIT. Creo, Creo Parametric, Creo.js and Windchill are trademarks of PTC Inc. This project is not affiliated with PTC.
