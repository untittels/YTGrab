# YTGrab — build a YouTube downloader .ipa from Windows, no Mac

A SwiftUI app that pulls a YouTube video from a URL (up to 1080p via native
AVFoundation muxing). This repo builds itself into an `.ipa` on GitHub's free
Mac runners, so you never need Xcode or a Mac — you just sideload the result.

---

## The whole pipeline

```
push code  →  GitHub Actions (free Mac)  →  unsigned .ipa  →  Sideloadly re-signs  →  your iPhone
```

Apple's rule you can't dodge: an `.ipa` must be built on macOS once, and signed
with *your* Apple ID to run on *your* phone. CI handles the build; Sideloadly
handles the signing on your Windows PC. Nobody else's signature works on your device.

---

## Step 1 — Put this on GitHub

1. Make a free account at <https://github.com> if you don't have one.
2. Install **Git for Windows**: <https://git-scm.com/download/win>.
3. Edit `project.yml` — replace **both** `com.yourname` lines with your own,
   e.g. `com.larpbase`. (Just needs to be unique to you.)
4. In this `YTGrab` folder, open PowerShell and run:

   ```powershell
   git init
   git add .
   git commit -m "YTGrab initial"
   gh repo create YTGrab --private --source=. --push
   ```

   (No `gh` CLI? Make an empty repo on github.com, then:
   `git remote add origin https://github.com/YOURNAME/YTGrab.git`,
   `git branch -M main`, `git push -u origin main`.)

## Step 2 — Let CI build the .ipa

- The push auto-triggers the **Build IPA** workflow (see `.github/workflows/build.yml`).
- Go to your repo → **Actions** tab → click the running job. ~3–5 min.
- When it's green, scroll to **Artifacts** → download **`YTGrab-ipa`**.
- Unzip it → you have `YTGrab-unsigned.ipa`. That's your app.

If it fails: open the failed step's log. 99% of first failures are a typo in
`project.yml` or YouTubeKit's `branch: main` moving — pin it to a release tag
under Releases on its GitHub page and re-push.

## Step 3 — Sideload onto your iPhone (Windows)

Using **Sideloadly** (easiest from Windows):

1. Install iTunes + iCloud (the Apple versions, not the Microsoft Store ones) so
   Windows can talk to the phone. Then grab Sideloadly: <https://sideloadly.io>.
2. Plug your iPhone in via USB, unlock it, tap **Trust**.
3. Open Sideloadly. Drag `YTGrab-unsigned.ipa` onto it.
4. Enter your **Apple ID** (a free one works). Sideloadly signs the app with it.
5. Hit **Start**. It installs to the phone.
6. On iPhone: **Settings → General → VPN & Device Management → your Apple ID → Trust**.
7. Launch YTGrab.

> Free Apple ID = the app expires after **7 days**. Re-run Sideloadly to refresh it.
> AltStore can auto-refresh over Wi-Fi if you'd rather not plug in weekly.

## Step 4 — Use it

1. Copy a YouTube link, paste it in.
2. Pick **Fast** (≤720p, one file) or **Best** (up to 1080p, muxed).
3. Download → file lands in **Files → On My iPhone → YTGrab**, or hit Share to
   drop it into Photos.

---

## How the code is laid out

| File | Does |
|------|------|
| `Sources/Downloader.swift`   | Orchestrates: fetch streams, pick quality, download, mux |
| `Sources/FileDownloader.swift` | URLSession download with real progress |
| `Sources/Muxer.swift`        | Native AVFoundation remux of video+audio → one mp4 |
| `Sources/ContentView.swift`  | The UI |
| `project.yml`                | XcodeGen spec → generates the .xcodeproj |
| `.github/workflows/build.yml`| The CI that produces the .ipa |

## Known limits

- **1080p is the ceiling.** 4K on YouTube is VP9/AV1 (webm), which AVFoundation
  can't passthrough. Real 4K needs an ffmpeg dependency — not wired in here.
- **Extraction can break.** YouTube changes its internals; if downloads start
  failing, bump the `YouTubeKit` version in `project.yml` and re-push.
