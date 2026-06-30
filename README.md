# Travel Guide

A Flutter app for saving personal travel notes on Google Maps.

## Features

- Tap the map to select a point.
- Add a place name and notes.
- Save places locally with `shared_preferences`.
- Reopen saved notes from map markers or the saved places panel.
- Delete saved notes.

## Google Maps API key

Create a Google Maps Platform API key with Maps SDK access for the platforms
you want to run.

### Android

Pass the key as a Gradle property:

```powershell
flutter run --dart-define=GOOGLE_MAPS_API_KEY=your-key -PMAPS_API_KEY=your-key
```

You can also place `MAPS_API_KEY=your-key` in
`android/gradle.properties` for local development.

### iOS

Set `GOOGLE_MAPS_API_KEY` in the iOS build settings, or add it to the scheme's
environment/build configuration before running from Xcode.

### Web

Replace `YOUR_GOOGLE_MAPS_API_KEY` in `web/index.html` with your browser API
key before running a web build.

## Run

```powershell
flutter pub get
flutter run
```
