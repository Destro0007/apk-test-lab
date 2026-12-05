# APK Test Lab

Test any Android APK in a real emulator for **free**, with no installs. You get a pass/fail report and screenshots.

## What it checks (about 25 checks in one run)
**About the APK (no phone needed)**
- Version, size, min and target Android version, debug or release build
- Permissions, with a warning for sensitive ones (camera, contacts, SMS, location, storage, overlay, install packages)
- Signature valid or not, and whether it uses the Android debug key
- Native code (which CPUs it supports)
- Warns if the target SDK is too old for Google Play

**Running in an emulator (Android 14)**
- Installs, opens, and how fast it starts
- Memory use at start
- Missing screen-reader labels (accessibility)
- Small phone screen, tablet-size screen, landscape, dark mode, and 200% large text, each with a screenshot and a crash check
- Goes to Home and comes back (resume)
- Opens after clearing all its data (first-run)
- 600 random taps stress test for crashes and freezes
- Works with no internet (airplane mode)
- Shows error lines from the app log
- **Crash explained:** if the app crashes, the report says in plain words what kind of error it was, where in your code, and the likely cause
- Optional: your own tap script, with text that must appear

You get a table of passes, warnings and failures, a screenshot of every variation, and one overview image.

## How to use it (about 5 minutes, all on github.com)
1. Click **Use this template → Create a new repository** (a private repo is fine). Your own copy uses your own free GitHub minutes.
2. In your copy, open **Actions → Test my APK → Run workflow**.
3. Paste a direct link to your APK in **apk_url**, or upload your APK into the `apks/` folder first and type its name in **apk_file**.
4. Wait about 6 minutes, open the finished run, and read the **Summary**. Screenshots and the overview image are under **Artifacts** (download the zip).

### Compare two versions
Paste the link to your previous APK in **apk_url_old**. The report adds a table comparing size, start time, memory and problems, and marks anything that got worse.

### Try it on a broken app
Run **Build demo sample (crashy)** once from the Actions tab. It puts a deliberately broken `crashy.apk` in the `apks/` folder. Then run **Test my APK** with `apk_file` = `crashy.apk`, taps `Crash_now` and see the crash explained.

### Saved test steps (recommended)
Write the steps your app should pass in a small text file in your repo, for example `tests/steps.txt`:
```
tap Add a task
type Buy milk
tap Add
expect Buy milk
```
Commands: `tap`, `type`, `wait`, `back`, `expect`, `expect_not`. Every step gets a screenshot (`s-01.png`, `s-02.png` …) and a pass/fail line. If a step fails, the run stops there and tells you why. See `tests/example-steps.txt`.
Run it from **Actions → Test my APK → Run workflow** and type the file path in **steps_file**.

### Automatic tests on every upload
Upload or replace an APK in the `apks/` folder and the lab starts by itself. If `tests/steps.txt` exists it is used. The run turns **green (pass)** or **red (fail)** on your commit list, so you can see at a glance whether the latest build is OK.

### Every warning comes with a fix
Warnings and failures in the report include a **How to fix** line in plain words.

### Optional tap test
- `taps`: buttons to tap, separated by spaces. Use `_` for a space inside a name, `type:hello` to type text.
- `expect`: text that must be on screen after the taps.
- Example: taps `Bill_amount type:200 Tip_10%`, expect `Total:_220.00`

## Limits
- Android 14 emulator, no Google Play services, no camera, no real gamepad or sensors, no real mobile network.
- Reports problems it can detect. It can't judge whether the app is nice to use, or whether every feature does what you meant.
- It can't read a screen that redraws constantly (a running stopwatch): check the screenshot then.
- Only test APKs you own or are allowed to test.
- Free GitHub accounts have a monthly minutes limit; private repos use it up faster.
