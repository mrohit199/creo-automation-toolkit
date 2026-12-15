# Creo Pad

*Write-up only: an experiment that led to [Creo Keys](../creo-keys/).*

**A phone on the desk becomes a shortcut pad for Creo, and its buttons follow what you're doing.**

## What it does

- The phone shows big buttons for the current Creo mode (drawing, part, assembly, sketch) and switches as you work.
- Phase 2 also follows the current selection and the open feature tool, read live from Creo's trail file.
- Works over **Bluetooth** (Chrome's Web Bluetooth on the phone, a small Windows BLE helper on the PC), because office Wi-Fi and hotspots were blocked.
- One phone can drive two PCs: the laptop forwards each press to whichever PC was used last.

## Interesting problems solved

- **Which buttons matter.** A script mined a year of trail files (about 120,000 commands, about 70% by mouse) to pick the most used commands.
- **Bluetooth without bonding.** Chrome on Android can't bond, so pairing uses a short PIN that issues the phone a token.
- **One write at a time.** Android allows one Bluetooth operation at a time, so the page queues them and never retries a write (a retry duplicated button presses).

Lesson: holding a phone turned out less comfortable than expected, so the same mode-aware idea moved to the keyboard as **Creo Keys**.

Built with Creo.js, Python, C# (WinRT Bluetooth), Web Bluetooth and Playwright tests.
