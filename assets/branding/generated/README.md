# Generated branding (Phase 1, task 1.4)

Source: `../logo.jpg` (APP logo, 221×228, white background).
Method: flood-fill white connected to the border → transparent (interior white dove preserved), then Lanczos upscale to a 1024×1024 master.

- `logo-transparent.png` — 1024×1024 transparent master (app icon / splash / login source).
- `android/` — `ic_launcher-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}.png` (48/72/96/144/192), `ic_launcher_foreground.png` (432, adaptive), `play-512.png` (512, Play Store).
- `ios/` — `Icon-App-{20..1024}.png` (13 sizes for AppIcon set).
- `windows/` — `app_icon.ico` (multi-size 16/24/32/48/64/128/256).

Note: the source logo is low-resolution (221px), so large icons are upscaled and will look soft. A higher-resolution source should be requested for production; the pipeline above can be re-run on it unchanged.
`../logo-source.png` (Infoflex) is NOT an app icon — it is only for "Built by Infoflex" (splash footer, About, installer publisher, docs covers).
