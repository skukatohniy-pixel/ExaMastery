# ЦЭ / ЦТ Подготовка 2026 (Физика, Математика, Русский язык)

Единое офлайн-приложение на **Flutter** для подготовки к ЦЭ/ЦТ с профилем, умным черновиком, плавающим калькулятором, ИИ-репетитором и облачной синхронизацией через Google / Firebase.

## Что внутри
- **Физика**: 4 раздела, 10 подтем, теория + 30 примеров, 550 задач, 4 мини-теста, Супертест.
- **Математика**: 4 раздела, 10 папок, теория + примеры, 550 задач, 4 мини-теста, Супертест.
- **Русский язык**: 10 разделов, справочник/лайфхаки/словарные слова, 414 задач, 10 мини-тестов, Супертест.
- **Итого**: **1 514 задач** + мини-тесты и супертест.

## Как собрать APK (2 способа)

### Способ 1: Без установки программ — через GitHub Actions
1. Создайте новый репозиторий на GitHub и загрузите туда содержимое этой папки (`ct_prep_app`).
2. Перейдите во вкладку **Actions** → выберите **Build Release APK** → нажмите **Run workflow** (или просто сделайте `git push`).
3. Через 3–4 минуты скачайте готовый `app-release.apk` из раздела **Artifacts**.

### Способ 2: Локально на компьютере
```bash
flutter pub get
flutter build apk --release
```
Готовый файл появится по пути: `build/app/outputs/flutter-apk/app-release.apk`.

## Как подключить синхронизацию по Google-аккаунту (Firebase)
Приложение уже работает офлайн без Firebase. Чтобы включить облачную синхронизацию:
1. Создайте проект в [Firebase Console](https://console.firebase.google.com/).
2. Добавьте Android-приложение с package name **`by.ctprep.app`** и скачайте **`google-services.json`**.
3. Положите `google-services.json` в папку `android/app/`.
4. В файле `android/build.gradle` раскомментируйте строку:
   `classpath 'com.google.gms:google-services:4.4.2'`
5. В Firebase Console включите:
   - **Authentication → Sign-in method → Google** (добавьте SHA-1 вашего ключа подписи, для debug-сборки его можно получить командой `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android`).
   - **Cloud Firestore → Create database**.
6. Пересоберите APK — вход через Google в Профиле начнёт синхронизировать прогресс между устройствами.
