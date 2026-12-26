# Розклад КПІ

Застосунок для Windows і Android: розклад групи з `api.campus.kpi.ua`, чергування 1-го і 2-го тижня, посилання на пари і сповіщення за київським часом.

## Що вміє

- Завантажує розклад групи (за замовчуванням ІП-о51, `groupId=5835`), зберігає його для роботи офлайн. Групу можна змінити в налаштуваннях.
- Сам визначає поточний тиждень через `/time/current`. Якщо API не відповідає, рахує від 1 вересня. Номер тижня можна виправити вручну.
- Підсвічує поточну і наступну пару, показує прогрес поточної.
- Посилання на Zoom, Google Meet чи Telegram для кожного предмета: одне спільне або окремо для лекцій і для практик та лаб.
- Два види сповіщень: за 5, 10, 15 чи 30 хв до пари і в момент її початку. У сповіщенні є кнопки «Перейти на пару» і «Нагадати за 5 хв».
- Під час сесії та канікул сповіщень про пари немає. Дати взято з [графіка освітнього процесу КПІ](https://osvita.kpi.ua/grafik) і записано в `lib/core/academic_calendar.dart`; паузу можна вимкнути в налаштуваннях.
- Новорічна тема зі снігом і гірляндою: сама вмикається з 1 грудня до 14 січня, або її можна вмикати вручну.
- Усі розрахунки йдуть у поясі Europe/Kyiv. Сповіщення приходять вчасно в будь-якій країні, а поруч можна показувати місцевий час.
- Мова: українська за замовчуванням, англійська в налаштуваннях.
- Windows 11: Fluent Design, NavigationView, фон Mica, системний акцентний колір.
- Android: Material 3, кольори зі шпалер (Material You), нижня навігація, edge-to-edge.

## Встановлення інструментів (один раз)

1. **Flutter SDK**: https://docs.flutter.dev/get-started/install/windows. Розпакуйте, додайте `flutter\bin` у PATH.
2. **Для збірки під Windows**: Visual Studio 2022 з навантаженням «Desktop development with C++».
3. **Для збірки під Android**: Android Studio (встановить Android SDK), потім `flutter doctor --android-licenses`.
4. **nuget.exe** (потрібен плагіну WebView на Windows): https://dist.nuget.org/win-x86-commandline/latest/nuget.exe. Покладіть у папку з PATH, наприклад `C:\flutter\tools-extra`. Джерело пакетів задає `NuGet.Config` у корені проєкту.
5. **Режим розробника Windows** (Параметри → Для розробників): потрібен Flutter для символічних посилань плагінів.
6. Перевірка: `flutter doctor`.

Примітка: у `windows/CMakeLists.txt` для плагіна `flutter_inappwebview_windows` задано `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS`, бо без цього Visual Studio 2026 його не компілює. Плагін сповіщень (`flutter_local_notifications` 23) цього не потребує.

Якщо збірка в PowerShell падає з помилками «Error when reading … Pub/Cache …», найімовірніше, винна кирилиця в шляху до проєкту. Виконайте `chcp 65001` перед `flutter run` або перенесіть проєкт у папку з латинською назвою.

У `windows/runner/main.cpp` процес завершується через `TerminateProcess` одразу після закриття вікна. Нативна частина `flutter_inappwebview_windows` падає, коли Windows вивантажує її DLL, і показує «Unknown Hard Error». На момент виклику рушій Flutter уже зупинений, тож дані не втрачаються.

Якщо компілятор не бачить файлів плагінів у `windows/flutter/ephemeral/.plugin_symlinks`, виконайте `flutter pub get`: він перестворить посилання на плагіни.

## Автозапуск і фонова робота

- **Windows.** У налаштуваннях є перемикач «Запускати разом із Windows» (типово вимкнено). Він додає запис у `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` з параметром `--autostart`. У цьому режимі застосунок без вікна оновлює розклад (якщо кеш старший за 3 год), планує сповіщення на 28 днів уперед і закривається приблизно за 2 с. Самі сповіщення показує Windows (`ScheduledToastNotification`), тому у фоні нічого не працює і пам'ять не займається.
- **Android.** Сповіщення планує `AlarmManager`, вони приходять без запущеного застосунку і переживають перезавантаження. Горизонт планування 28 днів, перепланування при кожному відкритті. На Xiaomi/HyperOS для надійності вимкніть обмеження батареї для застосунку («Без обмежень») і дозвольте автозапуск.
- Перевірка планових сповіщень: у налаштуваннях кнопка «Показати через 1 хв», після натискання закрийте застосунок.

## Іконки

Усі іконки генеруються з одного логотипа: `python tools/make_icons.py <logo.webp>` створює `windows/runner/resources/app_icon.ico`, іконки Android (звичайна й adaptive), білу іконку для рядка стану, логотип екрана запуску, `assets/icon/logo.png` і логотип сайту.

## Пам'ять

Release-збірка Windows у спокої займає близько 120 МБ (debug-збірка близько 250 МБ). Прихований браузер для оновлення розкладу запускається лише тоді, коли кеш старший за 6 годин, і на 3–6 секунд додає близько 300 МБ у дочірніх процесах, які потім завершуються. Release-збірка Windows також потребує шляху до проєкту без кирилиці (AOT-компілятор його не розуміє), тому збирайте з копії або перенесіть проєкт у латинську папку.

## Збірка під Android (Windows)

- Android Studio з компонентами: платформа API 37, Build-Tools, Platform-Tools, **Command-line Tools** і **NDK 28.2.13676358** (SDK Manager → SDK Tools → Show Package Details).
- Android Gradle Plugin не збирає проєкти зі шляхом, у якому є кирилиця. Якщо проєкт лежить у «Розклад пар», підключіть його як диск і збирайте звідти (диск зникає після перезавантаження):

```powershell
subst K: "C:\Users\<ім'я>\Desktop\Розклад пар"
cd K:\; flutter run -d <id-телефона>
```

  Надійніше перенести проєкт у папку з латинською назвою.
- На телефонах Xiaomi для встановлення через USB потрібен окремий дозвіл «Встановлення через USB» у параметрах розробника, а на екрані треба підтвердити запит.
- У `android/gradle.properties` вимкнено `kotlin.incremental`: інкрементальний кеш Kotlin не працює, коли проєкт на одному диску, а плагіни на іншому.
- WebView: на Windows WebView2 (`flutter_inappwebview_windows`), на Android `webview_flutter` (див. `lib/data/web_page_loader.dart`).

## Перший запуск

```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

Скрипт згенерує папки `android/` і `windows/`, додасть дозволи й приймачі сповіщень в AndroidManifest, увімкне desugaring у Gradle (потрібне для запланованих сповіщень) і завантажить залежності.

```powershell
flutter run -d windows
```

```powershell
flutter run -d <id-пристрою>
```

Тести логіки (розбір API, київський час, посилання):

```powershell
flutter test
```

## Збірка релізу

```powershell
flutter build windows --release
```

```powershell
flutter build apk --release
```

## Структура

```
lib/
  main.dart                    вибір інтерфейсу за платформою
  app/app_controller.dart      стан: розклад, тижні, поточна/наступна пара
  core/kyiv_time.dart          київський час і перерахунок у час пристрою
  core/strings.dart            тексти українською та англійською
  data/kpi_api.dart            клієнт api.campus.kpi.ua
  data/models.dart             пари, групи, посилання, розбір JSON
  data/settings.dart           налаштування і кеш (shared_preferences)
  services/notifications.dart  планування сповіщень і кнопки в них
  ui/android/                  Material 3
  ui/windows/                  Fluent
```

## Як працюють сповіщення

Сповіщення плануються на 28 днів уперед. Перепланування відбувається при кожному запуску, оновленні розкладу та зміні налаштувань. На Windows заплановані Toast-сповіщення доставляє сама система, навіть коли застосунок закритий. Тому відкривайте застосунок хоча б раз на чотири тижні. На Android сповіщення переживають перезавантаження телефона.

## Звідки беруться дані

- **Розклад і поточний тиждень**: сторінка `https://schedule.kpi.ua/?groupId=5835`. Сайт вбудовує в HTML об'єкт `{groupCode, scheduleFirstWeek, scheduleSecondWeek}` і поле `currentWeek`. Сторінка віддається лише справжнім браузерам (звичайному HTTP-клієнту відповідає 403), тому застосунок відкриває її у прихованому WebView (`lib/data/web_page_loader.dart`) і розбирає HTML (`SchedulePage` у `lib/data/kpi_api.dart`).
- **Список груп**: `https://cdn.cloud.kpi.ua/schedule-groups-ukrainian.json`.
- **Запасний шлях**: `api.campus.kpi.ua` (`/schedule/lessons`, `/group/all`, `/time/current`). Зараз він відповідає 403 стороннім клієнтам.
