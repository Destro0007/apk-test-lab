# APK Test Lab

Test any Android APK in a real emulator for **free**, with no installs. You get a pass/fail report and screenshots.

## What it checks
- The APK installs
- The app opens on screen
- It survives 300 random taps without crashing
- (Optional) You tell it which buttons to tap and what text should appear, e.g. tap `7 + 8 =` and expect `15`

## How to use it (about 5 minutes, all on github.com)
1. Click **Use this template → Create a new repository** (a private repo is fine). Your own copy uses your own free GitHub minutes.
2. In your copy, open **Actions → Test my APK → Run workflow**.
3. Paste a direct link to your APK in **apk_url**, or upload your APK into the `apks/` folder first and type its name in **apk_file**.
4. Wait about 4 minutes, open the finished run, and read the **Summary**. Screenshots are under **Artifacts**.

### Optional tap test
- `taps`: buttons to tap, separated by spaces. Use `_` for a space inside a name, `type:hello` to type text.
- `expect`: text that must be on screen after the taps.
- Example: taps `Bill_amount type:200 Tip_10%`, expect `Total:_220.00`

## Limits
- Android 14 emulator, no Google Play services, no camera, no real gamepad or sensors.
- It can't read a screen that redraws constantly (a running stopwatch): check the screenshot then.
- Only test APKs you own or are allowed to test.
- Free GitHub accounts have a monthly minutes limit; private repos use it up faster.
