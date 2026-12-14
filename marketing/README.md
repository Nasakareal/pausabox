# PausaBox marketing video pipeline

This folder contains the reproducible capture and editing pipeline for vertical
PausaBox ads. Production entrypoints and game behavior are not modified.

Generated deliverables are written to `marketing/videos/`.

## Workflow

1. Build the capture-only APK with
   `flutter build apk --debug -t lib/marketing_main.dart`.
2. Capture a new game with `./marketing/capture_game.ps1 -Name my_game`.
3. Add its source and three creative variants to `marketing/ads.json`.
4. Render everything with `./marketing/render_ads.ps1 -Force` or one game
   with `./marketing/render_ads.ps1 -Game my_game -Force`.
5. Validate format and decode every output with
   `./marketing/verify_videos.ps1`.

The renderer outputs H.264/AAC MP4 at 1080 × 1920, 30 FPS, with a hook in the
first two seconds, animated text overlays, an end card and original
commercially usable procedural audio. See `AUDIO_LICENSE.md`.
