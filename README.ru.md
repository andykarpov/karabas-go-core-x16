# Ядро Commander X16 для Karabas Go / Mini / Mini G

[English version](README.md)

Ядро, совместимое с Commander X16, для плат семейства Karabas Go (Xilinx Spartan-6 XC6SLX25). Порт [vinej/X16_Mister](https://github.com/vinej/X16_Mister) с [VERA](https://github.com/X16Community/vera-module) проекта X16 и обвязкой платы из [karabas-go-modules](https://github.com/andykarpov/karabas-go-modules).

| Плата | Файл ядра | Видео | Звук |
|---|---|---|---|
| Karabas Go | `x16.kg` | VGA | I2S ЦАП (PCM5102), MIDI-синтезатор |
| Karabas Mini | `x16.kg` | HDMI | HDMI, аналоговый выход (сигма-дельта), линейный вход, MIDI-синтезатор |
| Karabas Mini G | `x16.kg` | HDMI | HDMI, I2S ЦАП, линейный вход, MIDI-синтезатор |

Файл ядра — в `src/`. **ПЗУ X16 в комплекте нет**: его KERNAL и BASIC лицензированы только проекту X16. Возьмите `rom.bin` из официального [релиза x16-rom](https://github.com/X16Community/x16-rom/releases) (проверен R49) и положите на SD-карту как `/x16/rom.bin`.

Состояние: проверено на Mini G (R49: BASIC, клавиатура, мышь, джойстики, часы, YM2151 + PSG + PCM, SD-карта обоими способами, картриджи, файл NVRAM, MIDI). Сборки для Go и Mini на плате ещё не запускались.

## Возможности

- **Машина:** 65C816 (или 65C02, OSD) на 8 МГц, 512 КБ ПЗУ, 2 МБ банковой RAM, два 65C22 VIA, SMC (клавиатура и мышь PS/2), часы (MCP7940N: время платы, NVRAM в файле), джойстики в стиле SNES, две последовательные карты 16550.
- **VERA:** оригинальная VERA (48.0.1) со своими 128 КБ видеопамяти: тайминг VGA 640 × 480, слои, спрайты, FX, звук PSG и PCM. Режимы композит / RGB 15 кГц не используются (всегда 640 × 480).
- **Звук:** VERA (PSG + PCM) + YM2151 (IKAOPM) + линейный вход платы (и её MIDI-синтезатор).
- **SD-карта,** выбор в OSD: *Slot* — второй слот SD платы на SPI VERA, как на X16; *Image* — файл-образ (`.img`, FAT32) на SD-карте прошивки.
- **Картриджи:** пункт OSD загружает картридж в банки ПЗУ 32–255 и перезапускает машину в него: сырой образ ПЗУ (`.bin`) или типизированный `.crt` из `makecart` (его банки RAM доступны на запись, но не сохраняются). *Cart banks: All RAM* делает записываемыми все банки 32–255 (3,5 МБ «RAM картриджа», как в эмуляторе).
- **NVRAM:** настройки KERNAL (SRAM часов) хранятся в `/x16/saves/x16.sav`.
- **Последовательные порты:** UART 0 (`$9FE0`) — к модулю ESP платы (OSD Wi-Fi: On), UART 1 (`$9FE8`, MIDI-карта: 31 250 бод) — к MIDI-синтезатору платы.
- **Плата:** индикаторы уровня на передней панели.

Не сделано: VERA2 (дополнительный слой ядра MiSTer), сохранение банков RAM картриджа, порт IEC (на платах нет разъёма).

## Как начать

1. Скопируйте `x16.kg` (один файл для Go, Mini и Mini G) в корень SD-карты.
2. Положите `rom.bin` (из релиза x16-rom) в `/x16` на SD-карте. Для режима *Image* положите туда же образ FAT32 (`.img`).
3. Выберите Commander X16 в меню ядер. ПЗУ загрузится само, машина запустится до `READY.`

«Menu» — клавиша Windows на клавиатуре. BASIC набирайте строчными: Shift + буква даёт графику PETSCII, как на X16.

## Меню OSD

| Пункт | Значения | Горячая клавиша |
|---|---|---|
| ROM | ПЗУ X16 (`/x16/rom.bin`, загружается при старте) | |
| SD image | файл-образ `.img` (для SD card: Image) | |
| SD card | Slot (слот SD платы) / Image (файл-образ) | |
| CPU | 65C816 / 65C02 (перезапускает машину) | |
| Wi-Fi | Off / On (UART 0 к модулю ESP) | |
| Reset | сброс машины | F12 |
| Cartridge | картридж: `.crt` или сырой `.bin` (перезапускает машину в него) | |
| Cart banks | By cart / All RAM | |
| Eject cart | убирает картридж (следующий сброс загружает BASIC) | |

## Сборка

Клонируйте с `--recursive` (сабмодуль `modules`). ISE 14.7: `cd src && make` для всех плат или `make minig` для одной. Верхи Mini и Go (и часть тайминга их ucf) делаются из верха Mini G скриптом `src/tools/mktops.py`; `src/rtl/sv2v/x16_machine.v` — из SystemVerilog скриптом `src/tools/sv2v.sh`.

Проверки: `src/sim/run_checks.sh` (около 2 минут): машина в Verilator (процессоры через `ghdl --synth`) с тестовыми ПЗУ из `src/sim/tests` (VRAM на прослойке SRAM, видео, таймеры VIA, PSG, YM2151); `src/sim/tb_cart_ld.v` (iverilog): загрузчик картриджей. План и заметки по устройству — в [docs/PLAN.md](docs/PLAN.md), беклог — в [docs/BACKLOG.md](docs/BACKLOG.md).

## Лицензия

GPL v3 (см. [LICENSE](LICENSE)). Импортированные части сохраняют свои лицензии: vinej/X16_Mister (MIT), VERA (MIT, Frank van den Hoef), IKAOPM (BSD-2), P65C816 от srg320 (GPL-3), mj65c02 Михаэля Йоргенсена (MIT).

Commander X16 — товарный знак его владельцев. Этот проект с ними не связан.
