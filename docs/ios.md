# SKIP STONE на iPhone и iPad

## Какие файлы нужны

Экспорт рассчитан на Godot **4.8.stable.official.6b1d9928d**, обычную редакцию с GDScript. Установите [редактор и шаблоны 4.8-stable](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable) одной версии. Для сборки приложения нужен Mac с полной установкой Xcode, SDK iPhoneOS и Python 3.12. Цель проекта — устройство arm64, iOS 15+ и вертикальная ориентация. Мобильный рендерер Godot ограничивает совместимость моделями начиная с A12.

| Результат | Для чего подходит |
| --- | --- |
| `SkipStone.xcodeproj` вместе с соседними файлами | Открыть в Xcode, настроить подпись, собрать приложение |
| `SkipStone.ipa` | Проверить состав скомпилированного приложения arm64. Установка на обычный iPhone без подписи невозможна |
| Подписанный Ad Hoc IPA | Установить на устройства, включённые в профиль |
| Сборка в TestFlight | Раздать тестировщикам через App Store Connect |

Godot требует непустой Team ID даже для экспорта проекта. Значение `UNSIGNED00` в `export_presets.cfg` служит технической заглушкой. Идентификатор `com.tutovegor773.skipstone` предложен для тестов. Перед подписанием укажите свою команду и зарегистрированный Bundle ID.

## Экспорт на Mac

Закройте редактор на время сборки. В корне проекта выполните команды ниже. При необходимости поправьте путь к Godot. Установить `ios.zip` можно через менеджер шаблонов экспорта в Godot.

```bash
export GODOT=/Applications/Godot.app/Contents/MacOS/Godot
python3 -m venv "$HOME/.venvs/skip-stone-build"
source "$HOME/.venvs/skip-stone-build/bin/activate"
python -m pip install scons==4.9.1
bash tools/ios_compile.sh
bash tools/ios_build.sh
```

Первый сценарий сверяет SHA-256 исходников Godot, собирает Swift и Objective-C++ и создаёт `ios/plugins/SkipHaptics/SkipHaptics.{debug,release}.a` и `SkipHaptics.gdip`. Временные изменения SCons затрагивают только отдельную копию исходников движка. Два варианта библиотеки учитывают отличия ABI между шаблонами. Для симулятора нужен отдельный вариант библиотеки.

Второй сценарий импортирует проект, экспортирует в новую папку `builds/ios.XXXXXXXX`, проверяет подключение плагина и вызывает `xcodebuild` без подписи. Он проверяет наличие кода arm64, совпадение PCK с экспортом, файлы Info.plist и PrivacyInfo.xcprivacy, подключение CoreHaptics и упаковывает проверенное приложение в Payload/SkipStone.app внутри SkipStone.ipa. Последняя строка выводит путь к сборке. Расширение `.ipa` в параметрах команды Godot задаёт базовое имя проекта. При `application/export_project_only=true` Godot оставляет открываемый в Xcode проект.

Для экспорта только проекта из Godot выберите **Project → Export → iOS**. Включите **Plugins → SkipHaptics** после сборки библиотеки. В Windows доступен экспорт проекта Xcode с системной тактильной отдачей Godot. Для полноценной интеграции Core Haptics повторите оба сценария на Mac. Это также подготовит файлы с корректными для macOS правами доступа.

Команда `python3 tools/ios_validate.py путь_к_папке_экспорта` проверяет метаданные проекта, набор ресурсов всех пяти локаций и контрольные суммы записей `SkipStone.pck`. Укажите папку, содержащую `SkipStone.xcodeproj`. Вариант `--native` дополнительно требует подключения плагина. Второй сценарий автоматически выполняет строгую проверку перед компиляцией. После изменения или генерации новых ресурсов сначала выполните `godot --headless --path . --import`, чтобы они попали в пакет.

## Установка с Windows через Sideloadly

1. Войдите в GitHub, откройте успешный запуск [iOS device build](https://github.com/tutovegor773-coder/SKIP-STONE/actions/workflows/ios.yml) в ветке `codex/skip-stone`. Скачайте **SkipStone.ipa** из Artifacts. Содержимое IPA распаковывать не нужно.
2. Установите [Sideloadly с официального сайта](https://sideloadly.io/) и необходимые для вашей версии Windows компоненты Apple, перечисленные на этом сайте.
3. Подключите iPhone по USB, разблокируйте его, подтвердите доверие компьютеру и выберите устройство в Sideloadly. Перетащите туда `SkipStone.ipa`. В режиме подписи Apple ID введите свой Apple Account непосредственно в Sideloadly и нажмите **Start**. Не передавайте учётные данные через чат, исходники или GitHub Actions.
4. Если iOS потребует, включите [режим разработчика](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) и подтвердите доверие к своему профилю разработчика в настройках устройства. Срок действия профиля определяется Apple. Для продления может потребоваться повторная подпись.
5. Проверьте запуск, звук, бросок, повтор, сохранение прогресса и отдачу на телефоне. Неподписанная IPA сама по себе через «Файлы» не устанавливается. Установка через Sideloadly требует проверки на вашем устройстве.

В GitHub Actions IPA формируется из скомпилированного приложения для физического устройства. Сценарий `tools/ios_check_ipa.py` проверяет Payload, бинарный файл arm64, разрешение на запуск, метаданные iOS, декларацию приватности и совпадение игрового пакета с проверенным экспортом. Сборка не содержит данных Apple ID, сертификатов и provisioning profile.

## Установка на тестовый iPhone через Mac

1. В настройках Xcode добавьте Apple Account. Подключите iPhone, подтвердите доверие и включите Developer Mode при запросе.
2. Откройте свежий `SkipStone.xcodeproj`. В **Signing & Capabilities** выберите свою команду для всех конфигураций, уникальный Bundle ID и автоматическое управление подписью.
3. Для проверки проекта, экспортированного с `--export-release`, в **Edit Scheme → Run → Build Configuration** выберите **Release**. Для отладки экспортируйте в отдельную папку с `--export-debug`. Применяйте соответствующие шаблон и плагин вместе.
4. Выберите физический iPhone в качестве устройства и выполните **Product → Run**. На устройстве проверьте плавность кадров с Instruments, безопасные области, все режимы и физическую отдачу. Отдельно проверьте выключение вибраций, входящий звонок и возврат из фона.
5. Для TestFlight или App Store нужна команда Apple Developer Program. Установите новый номер сборки в `application/version`, перепроверьте фактическое использование API и Privacy Manifest, подпись, лицензии, метаданные и скриншоты. Затем используйте **Product → Archive → Validate App → Distribute App** и выберите App Store Connect. Для установки через Ad Hoc понадобится профиль с UDID тестовых устройств.

Подробности есть в [руководстве Apple по распространению](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases) и [инструкции по Ad Hoc](https://developer.apple.com/help/account/provisioning-profiles/create-an-ad-hoc-provisioning-profile/).

## Тактильная отдача

В `scripts/haptics.gd` находятся 15 наборов параметров. Событие задаёт интенсивность, резкость, продолжительность одного импульса и число импульсов. Отдельный коэффициент зависит от настройки игрока. События натяжения ограничены одним импульсом за 95 мс.

Нативный плагин регистрирует `Engine.get_singleton("SkipHaptics")`. Очередь Swift запускает CHHapticEngine, отслеживает остановки и сброс, отбрасывает запоздалые сигналы и отключает движок в фоне. При ошибке воспроизведения доступна мягкая системная отдача UIKit. При отсутствии плагина GDScript вызывает `Input.vibrate_handheld` на мобильной платформе. Оборудование без вибромотора может не выдать тактильного сигнала.

`tests/haptics_test.gd` проверяет параметры и маршрутизацию через регистратор вызовов, ограничение частоты, отключение, паузу и возобновление работы. Ощущения, задержка и энергопотребление требуют реального устройства. См. [плагины iOS в Godot](https://docs.godotengine.org/en/stable/tutorials/platform/ios/ios_plugin.html) и [восстановление Core Haptics](https://developer.apple.com/documentation/corehaptics/preparing-your-app-to-play-haptics).

## GitHub Actions

При push в `main` или `codex/**` и при pull request запускаются два независимых процесса. Ручной запуск доступен после появления workflow в основной ветке.

- **Godot checks** на Ubuntu проверяет импорт, физику, тактильные сигналы и игровой сценарий. Процесс останавливается также при сообщениях Godot об ошибках.
- **iOS device build** использует [стандартный runner macos-26-intel](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) с [установленным Xcode 26](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-Readme.md). При ручном запуске по умолчанию выбран macos-15-intel. Параметр host позволяет также выбрать macos-26, macos-15 или macos-26-intel. Редактор выбирается по процессору Mac. Плагин и приложение всегда компилируются для iPhone и iPad на arm64. Версия Xcode и SDK печатаются в лог. Процесс проверяет SHA-512 загрузок, компилирует плагин, экспортирует проект, собирает и проверяет неподписанное приложение. Артефакт `SkipStone.ipa` хранится 14 дней.

Оба процесса обходятся без пользовательских GitHub Secrets. Публикация и подпись автоматически не выполняются. Для будущего отдельного защищённого задания подписи подготовьте секреты окружения GitHub. Имена в таблице предложены для такого задания.

| Имя | Содержимое |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | Сертификат Apple Distribution с закрытым ключом, экспортированный в .p12 и закодированный в Base64 |
| `P12_PASSWORD` | Пароль контейнера .p12 |
| `BUILD_PROVISION_PROFILE_BASE64` | Профиль .mobileprovision того же типа распространения, команды, App ID и сертификата в Base64 |
| `KEYCHAIN_PASSWORD` | Случайный пароль временной связки ключей runner |

Team ID и Bundle ID могут быть переменными окружения. Для автоматической загрузки через App Store Connect API дополнительно нужны Key ID, Issuer ID и приватный ключ .p8. Держите их в отдельном защищённом окружении. Не передавайте ключи сборкам из pull request. См. [инструкцию GitHub по сертификатам Apple](https://docs.github.com/en/actions/use-cases-and-examples/deploying/installing-an-apple-certificate-on-macos-runners-for-xcode-development).

## Локальный экспорт подписанной IPA для зарегистрированных устройств

Сценарий `tools/ios_sign_local.sh` предназначен для владельца платной команды Apple Developer на доверенном Mac с Xcode 26. Для одиночной проверки с обычным Apple Account используйте запуск из Xcode по инструкции выше. Перед экспортом Ad Hoc зарегистрируйте iPhone в команде, подтвердите доступ к сертификатам и профилям в Xcode и проверьте уникальность Bundle ID.

```bash
export APPLE_TEAM_ID="ВАШ_TEAM_ID"
export APPLE_BUNDLE_ID="ВАШ_BUNDLE_ID"
bash tools/ios_sign_local.sh "/путь/к/папке/со/SkipStone.xcodeproj"
```

Сценарий даёт Xcode разрешение на автоматическое обновление профилей в Apple Developer, архивирует проект и экспортирует локальную IPA методом release-testing. Затем проверяет наличие профиля и корректность подписи приложения. Для установки используйте Xcode Devices and Simulators либо Apple Configurator на зарегистрированном устройстве. Публикация в App Store Connect и отправка ключей в GitHub не выполняются. Без учётной записи, сертификатов и тестового iPhone сценарий подписи не проверен.
