# Maintaining this skill

This public skill is a cleaned copy of a private working skill. Updates flow one way: **private first, then a cleaned copy here.**

## Publishing an update

1. **Change the private skill first** and use it until the lesson is proven in Creo.
2. **Copy the new section here and clean it:**
   - Real part, drawing and model numbers become demo names (`DWG-1001-BRACKET-MAIN`, `DEMO-PCB-50`).
   - Company, customer, product and coworker names, internal server names, network or cloud-drive paths, and personal folders (`C:\Users\<name>`) are removed or made generic.
   - Internal mapkey names and company standards become generic wording ("your own revision parameter").
   - Keep the technical facts: API calls, what fails, what works, timings.
3. **Audit:** search the whole repo for the private list of sensitive terms (kept outside this repo). Expect zero hits, apart from known false positives such as Creo version numbers.
4. **Commit** with a message that says what was learned, for example `Add drawing table editing lessons`, then **push** to `main`.
5. If the change adds a topic, add a line under "What's inside" in the README.

## What never goes in this repo

Creo models, drawings, exported PDF/DXF/STEP files, `config.pro`, screenshots of real drawings, or anything copied from a company system.
