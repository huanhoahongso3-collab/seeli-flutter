#!/usr/bin/env bash
# Generates the iOS / Android runners with `flutter create`, then applies the SEELI
# overlay (native/ios, android/app/src/main) and project settings.
#
#   scripts/setup_native.sh            # both platforms
#   scripts/setup_native.sh ios        # or: android
#
# The generated ios/ folder and the generated parts of android/ are not committed;
# re-run this script after pulling changes to the overlay.
#
# Android signing: when secrets/key.properties exists (storeFile, storePassword,
# keyAlias, keyPassword; storeFile is relative to secrets/), debug and release builds
# are signed with that key. Google Sign-In on Android only works when the signing
# key's SHA-1 is registered for com.tunnaduong.seeli in Google Cloud Console.
set -euo pipefail
cd "$(dirname "$0")/.."

PLATFORMS="${1:-all}"
TEAM_ID="62H5L8QDTS"
IOS_TARGET="17.0"
ANDROID_COMPILE_SDK="37"
ANDROID_MIN_SDK="26"

need() { grep -q "$1" "$2" || { echo "setup_native: expected '$1' in $2 (Flutter template changed?)" >&2; exit 1; }; }

setup_ios() {
  rm -rf ios
  flutter create --platforms=ios --org com.tunnaduong --project-name seeli . >/dev/null
  cp native/ios/Runner/AppDelegate.swift native/ios/Runner/Info.plist native/ios/Runner/Runner.entitlements ios/Runner/
  rm -rf ios/Runner/Assets.xcassets/AppIcon.appiconset
  cp -R native/ios/Runner/Assets.xcassets/AppIcon.appiconset ios/Runner/Assets.xcassets/

  local pbx=ios/Runner.xcodeproj/project.pbxproj
  need 'PRODUCT_BUNDLE_IDENTIFIER = com.tunnaduong.seeli;' "$pbx"
  perl -pi -e "s/IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;/IPHONEOS_DEPLOYMENT_TARGET = ${IOS_TARGET};/g" "$pbx"
  # Runner target only (RunnerTests has a different bundle ID): wire the entitlements
  # (Sign in with Apple, app group) and the team for automatic signing.
  perl -pi -e "s/^(\s*)PRODUCT_BUNDLE_IDENTIFIER = com\.tunnaduong\.seeli;\n/\$1PRODUCT_BUNDLE_IDENTIFIER = com.tunnaduong.seeli;\n\$1CODE_SIGN_ENTITLEMENTS = Runner\/Runner.entitlements;\n\$1DEVELOPMENT_TEAM = ${TEAM_ID};\n/" "$pbx"

  if [ ! -f ios/Podfile ]; then
    flutter pub get >/dev/null
  fi
  if [ -f ios/Podfile ]; then
    perl -pi -e "s/^#?\s*platform :ios, .*/platform :ios, '${IOS_TARGET}'/" ios/Podfile
  fi
  echo "iOS runner ready (team ${TEAM_ID}, iOS ${IOS_TARGET})."
}

setup_android() {
  local overlay
  overlay="$(mktemp -d)"
  cp -R android/app/src/main/. "$overlay/"
  rm -rf android
  flutter create --platforms=android --org com.tunnaduong --project-name seeli . >/dev/null
  rm -rf android/app/src/main/kotlin
  cp -R "$overlay/." android/app/src/main/
  rm -rf "$overlay"

  local gradle=android/app/build.gradle.kts
  need 'compileSdk = flutter.compileSdkVersion' "$gradle"
  need 'compileOptions {' "$gradle"
  perl -pi -e "s/compileSdk = flutter\.compileSdkVersion/compileSdk = ${ANDROID_COMPILE_SDK}/;
               s/targetSdk = flutter\.targetSdkVersion/targetSdk = ${ANDROID_COMPILE_SDK}/;
               s/minSdk = flutter\.minSdkVersion/minSdk = ${ANDROID_MIN_SDK}/;
               s/compileOptions \{/compileOptions {\n        isCoreLibraryDesugaringEnabled = true/" "$gradle"
  # Inside build.gradle.kts `java` is the Gradle extension, so import the class.
  { echo 'import java.util.Properties'; cat "$gradle"; } > "$gradle.tmp" && mv "$gradle.tmp" "$gradle"
  cat >> "$gradle" <<'EOF'

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

// SEELI: sign with the key in secrets/key.properties when it exists (see scripts/setup_native.sh).
val seeliKeyFile = rootProject.file("../secrets/key.properties")
if (seeliKeyFile.exists()) {
    val seeliKey = Properties().apply { seeliKeyFile.inputStream().use { load(it) } }
    android {
        signingConfigs {
            create("seeli") {
                storeFile = seeliKeyFile.parentFile.resolve(seeliKey.getProperty("storeFile"))
                storePassword = seeliKey.getProperty("storePassword")
                keyAlias = seeliKey.getProperty("keyAlias")
                keyPassword = seeliKey.getProperty("keyPassword")
            }
        }
        buildTypes {
            getByName("debug") { signingConfig = signingConfigs.getByName("seeli") }
            getByName("release") { signingConfig = signingConfigs.getByName("seeli") }
        }
    }
}
EOF
  cat >> android/build.gradle.kts <<EOF

subprojects {
    if (project.name != "app") {
        afterEvaluate {
            plugins.withId("com.android.library") {
                extensions.configure<com.android.build.gradle.LibraryExtension> {
                    compileSdk = ${ANDROID_COMPILE_SDK}
                }
            }
        }
    }
}
EOF
  if [ -f secrets/key.properties ]; then
    echo "Android runner ready, signed with secrets/key.properties."
  else
    echo "Android runner ready, signed with the default debug key (no secrets/key.properties)."
  fi
}

case "$PLATFORMS" in
  ios) setup_ios ;;
  android) setup_android ;;
  all) setup_ios; setup_android ;;
  *) echo "usage: $0 [ios|android|all]" >&2; exit 2 ;;
esac
