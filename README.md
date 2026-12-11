# Rapid Crisis Response (RCR)

Rapid Crisis Response is a project combining a Flutter mobile application and a web-based emergency response interface.

## Project Structure

```text
rapid-crisis-response/
+-- app/                 # Flutter mobile application
|   +-- lib/
|   +-- android/
|   +-- ios/
|   +-- assets/
|   +-- test/
|   +-- web/             # Flutter web support files
|   +-- pubspec.yaml
|
+-- web/                 # Web-based interface and admin panel
    +-- index.html
    +-- admin.html
    +-- resolved.html
    +-- style.css
    +-- admin.css
    +-- script.js
    +-- admin.js
```

## Technologies

- Flutter and Dart
- HTML
- CSS
- JavaScript
- Firebase

## Running the Flutter Application

1. Install Flutter and configure your development environment.
2. Open a terminal in the `app` directory.
3. Install dependencies:

```bash
flutter pub get
flutter run
```

## Opening the Web Interface

Open `web/index.html` using a local development server or browser.

## Firebase Configuration

The Flutter application uses the Firebase project configured in its Firebase configuration files.

## Important

The `app/web/` directory belongs to Flutter. The root `web/` directory contains the separate web interface and admin panel.