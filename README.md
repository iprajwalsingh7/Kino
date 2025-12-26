# 🎬 Kino - Personal Entertainment Tracker

**Kino** is a modern, offline-first Flutter application designed to help you track your movie and TV show watching habits. Built with performance and aesthetics in mind, it leverages **Isar Database** for lightning-fast local storage and the **TMDB API** for rich metadata.

![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white)
![Dart](https://img.shields.io/badge/dart-%230175C2.svg?style=for-the-badge&logo=dart&logoColor=white)
![Isar](https://img.shields.io/badge/Isar-Database-purple?style=for-the-badge)
![Riverpod](https://img.shields.io/badge/Riverpod-State%20Management-blue?style=for-the-badge)

## ✨ Features

-   **🔍 Explore**: Discover trending movies and TV shows or search for your favorites using the TMDB API.
-   **📂 Library**: Organize your collection into "Watching", "Plan to Watch", and "Completed".
-   **✔️ Progress Tracking**: Track episodes for TV shows and mark specific seasons/episodes as watched.
-   **📊 Statistics**: View detailed stats on your profile, including total hours watched, total episodes, and more.
-   **⚡ Quick Add**: Instantly add items to your library from the explore feed.
-   **📶 Offline-First**: All your library data is stored locally. The app works perfectly offline once data is synced.
-   **💾 Backup & Restore**: Export your library to a JSON file and restore it on any device.
-   **🎨 Modern UI**: A sleek, dark-themed interface with smooth animations and dynamic layouts.

## 📱 Screenshots

| Explore | Details | Library | Profile |
|:---:|:---:|:---:|:---:|
| *(Add Screenshot)* | *(Add Screenshot)* | *(Add Screenshot)* | *(Add Screenshot)* |

## 🚀 Installation (APK)

You can download the latest `.apk` from the [Releases](https://github.com/YOUR_USERNAME/kino/releases) page.

1.  Download `app-release.apk`.
2.  Install it on your Android device (you may need to enable "Install from Unknown Sources").
3.  Enjoy!

## 🛠️ Building from Source

To run this project locally, you need [Flutter](https://flutter.dev/docs/get-started/install) installed.

1.  **Clone the repository**
    ```bash
    git clone https://github.com/YOUR_USERNAME/kino.git
    cd kino
    ```

2.  **Install Dependencies**
    ```bash
    flutter pub get
    ```

3.  **Generate Isar Code** (Required for Database)
    ```bash
    dart run build_runner build --delete-conflicting-outputs
    ```

4.  **Run the App**
    ```bash
    flutter run
    ```

5.  **Build Release APK**
    ```bash
    flutter build apk --release
    ```

## 🏗️ Tech Stack

-   **Framework**: Flutter
-   **Language**: Dart
-   **Database**: [Isar](https://isar.dev/) (NoSQL, ultra-fast)
-   **State Management**: [Flutter Riverpod](https://riverpod.dev/)
-   **Networking**: `http` package
-   **Image Caching**: `cached_network_image`
-   **API**: [The Movie Database (TMDB)](https://www.themoviedb.org/)

## 🤝 Contributing

Contributions are welcome!
1.  Fork the project.
2.  Create your feature branch (`git checkout -b feature/AmazingFeature`).
3.  Commit your changes (`git commit -m 'Add some AmazingFeature'`).
4.  Push to the branch (`git push origin feature/AmazingFeature`).
5.  Open a Pull Request.

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---
*Note: This product uses the TMDB API but is not endorsed or certified by TMDB.*
