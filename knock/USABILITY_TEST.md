# Professor Usability Test Script — Woxsen Faculty Location

Moderated 15-minute session script for testing the **Professor App UI** (`mobile/`, mock-only build) with Woxsen University faculty members.

## Session Setup

- **Participants:** 3–5 professors across different Android phone brands (Samsung, Xiaomi, Oppo/Vivo, OnePlus, Pixel).
- **Device & settings:** Android phone (or emulator) at `360×800` portrait. Run at least one session at **`1.3x` system font scale** and one in **Dark mode**.
- **Moderator rules:**
  - Read prompts calmly and neutrally. Do **not** point to buttons, use jargon (`BSSID`, `RSSI`, `foreground service`), or hint at menu names.
  - Ask participants to *think aloud* ("Tell me what you're looking for or expecting to happen.").
  - Note completion time, mis-taps, hesitations, and any exact words the participant reacts to.

### Intro Script

> "We are testing an early mock version of a campus location app designed for professors at Woxsen University. None of your real location data is being sent anywhere today. We are testing the app—not you—so if anything feels confusing or unclear, that helps us fix it. Please talk through what you expect as you tap."

---

## Task 1 — Turn Location Sharing On

- **Starting state:** Fresh install (`onboardingDone == false`), Step 1 of Onboarding ("What is shared").
- **Scenario prompt:** *"You are starting your day on campus and want students to see which building or floor you are on. Set up the app and turn location sharing on."*
- **Expected path:**
  1. Read Step 1 (*What is shared*) → tap **Continue**.
  2. Read Step 2 (*Privacy & consent*) → check the required consent box → tap **Continue**.
  3. Read Step 3 (*Permissions*) → tap **Grant permissions** (mock dialog grants).
  4. Land on **Home** and verify/flip **Sharing location** toggle to **On**.
- **Success criteria:**
  - Participant notices that the consent checkbox must be checked before continuing.
  - Participant can explain in their own words *what* students can see (campus building/floor/room when confident) and that they can turn it off or pause anytime.
  - Sharing toggle is visibly **On** on Home.
- **Observations to record:**
  - Time to finish onboarding: `____ sec`
  - Did they hesitate at the consent checkbox or try tapping a disabled **Continue** button?
  - Did the permission explanation make sense before the prompt?
  - Confusion / quotes: `_______________________________`

---

## Task 2 — Pause Sharing for 30 Minutes

- **Starting state:** **Home** screen, sharing is **On** (live room estimate visible).
- **Scenario prompt:** *"You are stepping into a private meeting for half an hour and do not want students to see your location during that time. Pause sharing for 30 minutes."*
- **Expected path:**
  1. Locate the pause control on **Home** (or in **Settings**).
  2. Open the **Pause sharing** bottom sheet.
  3. Select **30 min**.
  4. Return to **Home** and confirm the **Sharing paused** state and **Resume sharing** button appear.
- **Success criteria:**
  - Completes without needing moderator help.
  - Clearly distinguishes *pausing temporarily* from *turning sharing off* or *signing out*.
  - Can verify that students cannot see their location right now.
- **Observations to record:**
  - Time to pause: `____ sec`
  - Did they look for pause on **Home** first or go to **Settings**?
  - Did the resume time label feel reassuring and clear?
  - Confusion / quotes: `_______________________________`

---

## Task 3 — Set Availability to `Busy`

- **Starting state:** **Home** screen (resume sharing first if still paused).
- **Scenario prompt:** *"You are back in your cabin grading papers and can't take walk-in students right now. Update your status so students know you are busy."*
- **Expected path:**
  1. On **Home**, locate the availability selector (`Free`, `Busy`, `In class`, `Off duty`).
  2. Tap **Busy**.
- **Success criteria:**
  - Completed on the first attempt in under 15 seconds.
  - Participant is confident **Busy** is selected (black/white inversion + bold label).
- **Observations to record:**
  - Time to update status: `____ sec`
  - Did the monochrome selected vs unselected buttons feel obvious without color?
  - Confusion / quotes: `_______________________________`

---

## Task 4 — Add a Short Note for Students

- **Starting state:** **Home** screen.
- **Scenario prompt:** *"Leave a short note letting students know you are in a meeting until 4 PM."*
- **Expected path:**
  1. Scroll (if needed) to **Note for students** on **Home**.
  2. Type `"In meeting until 4 PM"`.
  3. Tap **Save note** and confirm the saved feedback appears.
- **Success criteria:**
  - Note is entered and explicitly saved (not left unsaved in the text field).
  - Keyboard does not hide the **Save note** button or cause layout clipping.
- **Observations to record:**
  - Time to save note: `____ sec`
  - Did they expect auto-save or understand **Save note**?
  - Was the text field comfortable to read and edit at `1.3x` font scale?
  - Confusion / quotes: `_______________________________`

---

## Task 5 — Find and Complete the Battery Guide

- **Starting state:** **Home** screen (with the battery setup warning banner visible because neither checklist item is ticked).
- **Scenario prompt:** *"You want to make sure your phone does not stop sharing your location between classes. Find the instructions for your phone brand and mark the setup steps complete."*
- **Expected path:**
  1. Tap the battery setup banner on **Home** (or open **Settings → Battery guide**).
  2. Select their phone brand (`Samsung`, `Xiaomi`, `Oppo/Vivo`, `OnePlus`, or `Pixel`).
  3. Read the steps and check both **Battery usage: Unrestricted** and **Background start / sleep protection**.
  4. Tap **Done** (or back) to return to **Home** and verify the warning banner is gone.
- **Success criteria:**
  - Finds the guide for their own phone brand.
  - Completes both checkboxes and confirms the warning banner disappears once back on Home.
- **Observations to record:**
  - Path chosen: `[ ] Home banner  [ ] Settings`
  - Time to complete: `____ sec`
  - Did the two checkbox labels match terms they recognize on their actual phone?
  - Confusion / quotes: `_______________________________`

---

## Post-Test Debrief (3–5 minutes)

Ask briefly and record exact phrasing:

1. **Trust & control:** *"At any point, were you unsure whether students could currently see your location?"*
2. **Uncertainty wording:** *(Show a floor-only or `"Location uncertain"` state)* *"What do you think this means? Would you prefer the app show a floor/block instead of guessing a room?"*
3. **Privacy comfort:** *"Is there anything in Settings (like auto-off at 6:00 PM, What students see, or Delete my data) that surprised you or felt missing?"*
4. **Readability (strict black & white):** *"How did the black-and-white look feel in terms of clarity—especially live vs stale dots and selected buttons?"*
5. **One change:** *"If you could change one thing to make this app easier to use between classes, what would it be?"*

## Notes Summary Template

| Participant | Phone Brand | Font Scale | Theme | T1 | T2 | T3 | T4 | T5 | Top Issue / Quote |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| P1 | | 1.0x | Light | | | | | | |
| P2 | | 1.3x | Light | | | | | | |
| P3 | | 1.0x | Dark | | | | | | |
| P4 | | 1.3x | Dark | | | | | | |
| P5 | | 1.0x | Light | | | | | | |
