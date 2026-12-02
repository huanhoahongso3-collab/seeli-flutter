# SEELI — Hybrid Native + Flutter Architecture (`hybrid-native-flutter`)

This branch (`hybrid-native-flutter`) uses a **Native-first Hybrid** architecture:

- **All existing / core features stay in native code**:
  - **Android (Jetpack Compose / Kotlin)**: `android/app/src/main/java/com/tunnaduong/seeli/` (from `seeli-android`: `MainActivity.kt`, `LockActivity.kt`, `core/`, `ui/`, `widget/SeeliWidgets.kt`).
  - **iOS (SwiftUI / Swift)**: `ios/Runner/` (`App/SeeliApp.swift`, `Core/`, `Components/`, `Screens/`, `Shared/`) and `ios/SeeliWidget/` (from `seeli-ios`).
- **Only new features going forward are built in Flutter**:
  - Write new feature screens in Dart under `lib/` (sharing `SeeliTheme`, `L10n`, `ApiClient`, and `AppStore`).
  - Register the feature route in `HybridFeatureRegistry.build()` inside `lib/hybrid/hybrid_entry.dart` (entrypoint `@pragma('vm:entry-point') void hybridMain()`).

## Launching New Flutter Features from Native

- **Android (Kotlin)**:
  ```kotlin
  SeeliFlutterBridge.openFlutterFeature(
      context = this,
      feature = "your_feature_name",
      token = currentJwtToken,
      language = L10n.currentCode
  )
  ```
  Implemented in `android/app/src/main/java/com/tunnaduong/seeli/SeeliFlutterBridge.kt` using `FlutterEngineCache` (`seeli_hybrid_engine`) and `MethodChannel("com.tunnaduong.seeli/bridge")`.

- **iOS (Swift)**:
  ```swift
  SeeliFlutterBridge.shared.openFlutterFeature(
      feature: "your_feature_name",
      token: currentJwtToken,
      language: L10n.shared.language.code
  )
  ```
  Implemented in `ios/Runner/SeeliFlutterBridge.swift` using `FlutterEngine` (`seeli_hybrid_engine`) and `FlutterMethodChannel("com.tunnaduong.seeli/bridge")`.

- **Closing back to Native**:
  Calling `HybridBridge.closeFeature()` (or pressing the system back button) sends `"closeFeature"` over `com.tunnaduong.seeli/bridge`, finishing the Android `FlutterActivity` or dismissing the iOS `FlutterViewController`.

## Rules for Agents & Contributors

1. **Do NOT rewrite existing native screens in Flutter** on this branch. Keep `android/app/src/main/java/...` and `ios/Runner/` as the source of truth for existing features.
2. **Do NOT run `scripts/setup_native.sh`** on `hybrid-native-flutter` (it deletes and regenerates `android/` and `ios/`). CI on this branch builds the committed `android/` and `ios/` projects directly.
3. **All new features** must be implemented in Dart/Flutter (`lib/`) and exposed through `HybridFeatureRegistry` in `lib/hybrid/hybrid_entry.dart`.
4. **Pure Flutter branch**: Full-Flutter code continues to live on `main`.
