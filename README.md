# SEELI — Flutter

*See more. Live more.*

Unified Flutter port of [`seeli-android`](https://github.com/tunnaduong/seeli-android) and [`seeli-ios`](https://github.com/tunnaduong/seeli-ios) (`com.tunnaduong.seeli`, v1.4.1).

## Features
- **Blind Camera & Release**: Shoot without preview (`Let go.`), 60-second memory note + private future-self note + optional location, offline-first outbox queue.
- **Reunion**: Photos sleep for ~30 days (or ~1 minute in Demo mode) and return with a slow blur-to-clear reveal and reflection journaling.
- **Let's Connect**: Friends via rotatable 8-char QR codes (`seeli://add`), once-only photo viewing with native screenshot/recording protection (`FLAG_SECURE` on Android, `UITextField` secure shield on iOS), Live Photo `.mov` playback, and 2-level moderated comment threads.
- **Memories & Tategaki**: Month-by-month archive with Japanese vertical writing (*tategaki*) and *wareki* dates.
- **5 Languages**: Vietnamese, Japanese, English, Russian, and Chinese with instant in-app switching.
- **Widgets & Deep Links**: `seeli://camera`, `seeli://memories`, `seeli://reunion`, `seeli://connect`, `seeli://add`.

## CI / Dev Releases
GitHub Actions runs `flutter analyze`, `flutter test`, builds `Seeli-dev-debug.apk` and unsigned `Seeli-dev.ipa`, and publishes both to the `dev` GitHub Release.
