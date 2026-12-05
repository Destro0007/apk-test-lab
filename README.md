# APK Test Lab

[![APK tests](badge/status.svg)](../../actions)

Test any Android APK in real emulators for **free**, with no installs. You get a clear pass / warning / fail report, screenshots, a video, a results web page and a plain-English fix for every problem.

## Quick start (about 5 minutes, all on github.com)
1. Click **Use this template → Create a new repository** (private is fine). Your copy uses your own free GitHub minutes.
2. In your copy open **Actions → Test my APK → Run workflow**.
3. Paste a direct link to your APK in **apk_url**, or upload your APK into the `apks/` folder and type its name in **apk_file**.
4. Wait 6 to 10 minutes, open the finished run and read the **Summary**. Screenshots, the video and `report.html` are under **Artifacts** (download the zip).

Try it first on the demo: run **Build demo sample (crashy)** once, then test `crashy.apk` and watch the crash get explained.

## What it checks (about 30 checks per Android version)
**About the APK**
- Version, size, minimum and target Android, debug or release build, CPU types
- Permissions, with a warning for sensitive ones
- Signature valid, and whether it uses the Android debug key
- **Security scan:** secret keys and tokens inside the APK, plain-http links, app data backup on, parts of the app open to other apps
- **Google Play readiness checklist** (information only): bundle format, target version, 64-bit, release signing, restricted permissions, privacy policy

**In the emulator**
- Installs, opens, how fast it starts, memory use
- Missing screen-reader labels (accessibility)
- Small phone, tablet, landscape, dark mode and 200% text
- **Languages:** Hindi and Arabic (right-to-left), with a check for text running off the screen (Android 13 and newer)
- Smoothness (slow frames), and CPU use while the app is hidden
- Goes to Home and back, opens after clearing all its data, works offline
- 600 random taps for crashes and freezes
- **Crash explained:** if the app crashes, the report names the error, the line of your code, and the likely cause in plain words

You also get a screenshot of each situation, an overview picture, and a **screen video** of the run (several short clips, because changing the screen size restarts the recording).

## Run on several Android versions
In **android_versions** type for example `29,34`. Common values: `29` Android 10, `31` Android 12, `33` Android 13, `34` Android 14, `35` Android 15 (up to 4 at once). You get a table with the result for each version. Each version takes its own emulator time.

## Saved test steps (recommended)
Write the steps your app should pass in a text file in your repo, for example `tests/steps.txt`:
```
tap Add a task
type Buy milk
tap Add
expect Buy milk
```
Commands: `tap`, `type`, `wait`, `back`, `expect`, `expect_not`. See `tests/example-steps.txt`.
- Every step gets a pass/fail line and a screenshot. A failing step stops the run and says why.
- By default your steps also run on a **small phone and a tablet screen** (set `steps_all_screens` to false to turn that off).
- Run it by typing the file path in **steps_file**.

### Don't want to write steps? Let the lab explore
Set **explore** to `true`. The lab taps through your app (it skips buttons like delete, pay and send) and writes a starter `generated-steps.txt` (in Artifacts). Edit it and keep it as `tests/steps.txt`.

## Automatic tests
- **On every APK upload:** put a new or changed APK in `apks/` and the lab starts by itself. If `tests/steps.txt` exists it is used. The commit turns green or red.
- **On pull requests:** open a pull request that changes an APK in `apks/` and the lab posts the results table as a comment.
- **Badge:** after each run `badge/status.svg` is updated. Show it in your README with `![APK tests](badge/status.svg)`.
- **Results web page:** each run saves `docs/latest.html`. To get a link, open **Settings → Pages**, choose branch `main` and folder `/docs`, then open `https://YOUR-NAME.github.io/YOUR-REPO/latest.html`. (Pages on a private repo needs a paid GitHub plan. Otherwise download `report.html` from Artifacts.)

## AI code helper (bring your own key)
Run **Actions → AI code helper**, type what you want ("fix the crash from the latest test report", "add a dark theme"), and the AI reads your source files and the latest test report, then opens a **pull request** with its changes. Nothing is merged without you reviewing it.
- **Login:** a Claude.ai or ChatGPT website login cannot be used, because those subscriptions do not include access for other tools. Instead add **one API key** as a secret: **Settings → Secrets and variables → Actions → New repository secret**, named `ANTHROPIC_API_KEY` (Claude), `OPENAI_API_KEY` (ChatGPT/OpenAI) or `OPENROUTER_API_KEY` (many models, some free). API use is billed per use by that company, except free models on OpenRouter.
- Keep your app's source in this repo (for example `app/src/`) and set `source_glob` to match it.
- The AI cannot change workflow files, keystores or APKs. It sees at most about 60 KB of source per request.
- The same `OPENROUTER_API_KEY` secret also adds an **AI advice** section to every test report.

## Compare two versions
Paste the previous APK link in **apk_url_old**. The report adds a table of size, start time, memory, problems and warnings, and marks anything that got worse.

## Optional quick tap test
`taps` (separated by spaces, `_` for a space, `type:hello` types text) and `expect` (text that must be on screen after). Example: taps `Bill_amount type:200 Tip_10%`, expect `Total:_220.00`.

## Limits
- Android emulators without Google Play services, no camera, no real gamepad, GPS, fingerprint or mobile network.
- It reports problems it can detect. It cannot judge whether the app is nice to use, or whether every feature does what you meant.
- The emulator draws in software and is slower than a phone, so smoothness numbers are hints, not verdicts.
- The language check needs Android 13 or newer; older versions skip it.
- A screen that redraws constantly (a running stopwatch) cannot be read automatically: check the screenshot.
- Only test APKs you own or are allowed to test.
- Free GitHub accounts have a monthly minutes limit; private repos use it up faster, and every extra Android version costs more minutes.

## Full depth extras
Set `depth` to `full` for about 50 more checks, including links that open the app, low storage, and whether the screen blocks screenshots (FLAG_SECURE).
