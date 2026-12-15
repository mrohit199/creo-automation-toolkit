# Creo.js Automation Skill

**A field guide for automating PTC Creo Parametric with Creo.js, written as an AI-assistant "skill" but readable by anyone.**

`SKILL.md` collects what was proven while building real Creo tools, mainly [Release Package](https://github.com/mrohit199/creo-release-package): what works, what silently fails, and the patterns to copy.

## What's inside

- How a Creo.js tool is structured (`creojs.js`, `text/creojs` block, page script) and why the bridge must be pinged before use
- Reading drawings, models and parameters; listing the Windchill workspace, working folder and session
- STEP export through the API, and why it needs a loaded export profile to leave out quilts and datums; why PDF and DXF exports need recorded macros (`RunMacro`) instead
- Window handling around `RunMacro`, `@SYSTEM` steps for file work, and passing results back to the page
- Reading and editing drawing tables: cells, rows, columns, merges and special symbols
- Rev tables, symbols, notes and parameters; Windchill check-out and check-in from Creo.js
- Following what the user does in Creo live (model type, picks and open tools from the trail file)
- Batch processing many drawings safely, file dialogs, page UI conventions
- Testing tools outside Creo with a fake bridge, and a debugging method that found the hidden causes

## Using it

**As a guide:** read [SKILL.md](SKILL.md).

**With Claude:** add this folder as a skill (for example copy it to `~/.claude/skills/creo-js-automation/` for Claude Code, or upload it under Skills in Claude settings). Claude then uses it whenever you ask it to build or fix a Creo tool.

**To make it your own:** click **Fork** at the top of this page. You get your own copy to change; if you improve something, open a pull request to share it back.

## License

MIT. Creo, Creo Parametric, Creo.js, J-Link and Windchill are trademarks of PTC Inc. This project is not affiliated with PTC.
