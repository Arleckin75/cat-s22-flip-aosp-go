# 64-битный AOSP 16 для CAT S22 Flip (в работе)

[English](README.md) | **Русский**

Эта ветка (`develop`) — работа над 64-битной прошивкой для CAT S22 Flip:
продукт `aosp_cat_s22a64` (`device/cat/s22a64`), путь к Android 17.
32-битная Go-прошивка — в ветке
[`cat-s22-flip-aosp-go-32`](https://github.com/Arleckin75/cat-s22-flip-aosp-go/tree/cat-s22-flip-aosp-go-32).
Этот файл — перевод [README.md](README.md); если они расходятся, верен
английский.

> **Пока не для пользователей.** Сборка для разработки (userdebug) с SELinux
> в режиме permissive, проверена на одном телефоне. Готовых образов нет.

| Часть | 64-битная прошивка |
| --- | --- |
| Android | AOSP 16 (`android-16.0.0_r2`), 64 бита (arm64 + arm), lunch `aosp_cat_s22a64-bp2a-userdebug` |
| Ядро | наше 4.19, [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel) (ветка `main`; для громкого динамика нужен `d15040184` или новее, тег `s22a64-kernel-2026-12-05` старше) |
| `vendor` | собирается из деревьев Mi-Thorium для msm8937 (их бинарные файлы Qualcomm/Xiaomi) плюс стоковые keymaster 4.0 и gatekeeper V30, которые HAL Mi-Thorium не могут заменить на доверенной ОС S22, и стоковая конфигурация звука V30 (mixer paths, калибровка ACDB, профили усилителя динамика) |
| Собираемые образы | `boot`, `recovery`, `super` (`system` + `vendor`) |
| Остаётся на телефоне | загрузчик, TrustZone, RPM, SBL, прошивка модема, DSP, `persist` (стоковые V30) |

## Состояние (2026-12-05)

Работает на телефоне: загрузка до экрана блокировки (около 67 с), экран,
сенсор, adb, зашифрованный `/data` (FBE на аппаратном keymaster), Wi-Fi
(2,4 ГГц, WPA2), радиостек и приложения телефонии и IMS Qualcomm
(запускаются, без падений), громкий динамик, основной микрофон, звук в
Bluetooth (A2DP), зарядка, внешний экран (часы, дата, батарея; включается
крышкой и кнопкой громкости), крышка гасит и включает основной экран, свои
оверлеи S22 и анимации загрузки и выключения.

Не работает или ещё не проверено: мобильная сеть, звонки и SMS (в тестовом
телефоне нет SIM), звонки и сообщения на внешнем экране, разговорный динамик,
камера (приложение падает), раскладка клавиатуры, датчики, SELinux enforcing. Проводного
разъёма для гарнитуры у S22 нет. Подробности:
[docs/S22A64.ru.md](docs/S22A64.ru.md).

## Как собирается

На сервере сборки с Linux, в дереве AOSP 16, синхронизированном по
`manifest/` с применёнными `patches/`:

1. ядро собирается из [cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel)
   (`build_cats22.sh`) и кладётся в `device/cat/s22a64/prebuilt/`;
2. скрипты из `scripts/s22a64/` кладут в дерево зависимости из Mi-Thorium и
   LineageOS и стоковые файлы keymaster и звука из собственных образов V30 того, кто
   собирает (здесь ничего из этого не хранится; список и источники — в
   [docs/S22A64.ru.md](docs/S22A64.ru.md));
3. `scripts/s22a64/build_s22a64_full.sh` собирает `boot.img`, `recovery.img`
   и `super.img`.

## Структура репозитория (64-битные части)

```
device/cat/s22a64/          дерево устройства (продукт, плата, fstab, VINTF keymaster и радио)
vendor/cat/lineage-compat/  то, что нужно деревьям на основе LineageOS и чего нет в AOSP
scripts/s22a64/             скрипты сервера сборки и их списки
docs/S22A64.md              состояние, зависимости, файлы (по-русски: docs/S22A64.ru.md)
manifest/, patches/         дерево AOSP 16, в котором идёт сборка
```

## Лицензии

Файлы, написанные для этого проекта, распространяются по
[Apache License 2.0](LICENSE) (заголовки SPDX). `device/cat/s22a64/device.mk`
и `vendor/cat/lineage-compat/mkdir*` адаптированы из LineageOS / Mi-Thorium
(Apache-2.0, их заголовки сохранены). Ядро под GPL-2.0, его можно
распространять (исходники:
[cat-s22-flip-kernel](https://github.com/Arleckin75/cat-s22-flip-kernel)).

Для `vendor` нужны бинарные файлы Qualcomm/Xiaomi из Mi-Thorium и стоковый
keymaster и файлы звука V30 (CAT/Qualcomm), которые здесь никогда не хранятся; из-за них
собранный `super.img` нельзя распространять публично.
