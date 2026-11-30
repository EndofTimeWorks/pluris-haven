# Pluris Haven

Pluris Haven is an offline-first app made by systems for systems, other
collectives, individuals, and anyone else who finds its tools useful. It does
not assume how many are present, what words they use, or what their experience
looks like.

The app works locally without an account or server. Network features are still
experimental.

## Targets

- `mobile`: Flutter app for Android and iOS.
- `website`: project website.
- `server`: optional backend prototype; it is not part of the current local
  app release scope.

## Current state

The mobile app supports local tracking and writing, file imports, and
password-protected backup exports. See [project state](docs/project-state.md)
for feature status and limits, and [mobile releases](docs/release/mobile.md) for
build and distribution details. General device sync, public hosted accounts,
and signed iOS distribution are not available.

## Install

- **Google Play:** testing-track builds when they are available to you.
- **Direct APK:** [official GitHub Releases](https://github.com/EndofTimeWorks/pluris-haven/releases).
- **Obtainium:** [Add Pluris Haven to Obtainium](https://plurishaven.app/obtainium).

Google Play and GitHub/Obtainium use APKs signed with the same Play app signing
key. The GitHub APK also has a separate Pluris Apps OpenPGP signature.
Obtainium follows official GitHub releases, including pre-alpha releases.

## Docs

- `docs/project-state.md`: product decisions and feature status
- `docs/engineering-readiness.md`: pre-alpha checks and remaining
  release work
- `docs/release/mobile.md`: mobile development builds and versioned releases
- `docs/mobile-accessibility.md`: accessibility rules and device checks
- `docs/product-goals.md`: product aims and language choices
- `docs/local-data-model.md`: local storage, encryption and archive formats
- `docs/local-api.md`: local read-only API and its limits
- `docs/distribution.md`: available build channels

## Mobile

For Android Studio, install the Android SDK first and set `ANDROID_SDK_ROOT`
(or `ANDROID_HOME`) to it. The bootstrap script will create ignored
`android/local.properties` only when one does not already exist.

```sh
mise trust
mise install
cd mobile
./tool/bootstrap_android_studio.sh
mise exec -- flutter analyze
mise exec -- flutter test
mise exec -- flutter run
```

Android Studio should open `mobile/` as the Flutter project.

Reusable build targets are available from the repository root:

```sh
scripts/build-mobile.sh android-debug
scripts/build-mobile.sh android-release
scripts/build-mobile.sh android-split
scripts/build-mobile.sh ios-check
scripts/build-mobile.sh ios-debug
```

The iOS targets require macOS and Xcode. Current CI can produce an unsigned IPA
that can be re-signed for tester installation with AltStore, SideStore, or
Sideloadly; it is not App Store/TestFlight-ready.

## Website

```sh
cd website
pnpm install
pnpm dev
```

## Privacy

Local data stays local by default. Any online connection must say:

- what service is being connected
- what data leaves the device
- who can read it
- how to disconnect
- what remains after disconnecting

Pluris Haven is a personal tracking and journaling tool. It is not medical
care, medical advice, crisis support, or a replacement for professional help.

## Licence

Pluris Haven is source-available for noncommercial use. Commercial use,
including selling builds or hosted access, requires a separate written licence
from EndofTimeWorks LLC, doing business as EndofTimeWorks. See
[LICENSE](LICENSE).
