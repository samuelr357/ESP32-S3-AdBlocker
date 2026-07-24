# 9M2PJU ESP32-S3 AdBlocker — N8R2 and N16R8

DNS sinkhole firmware for **ESP32-S3 DevKitC-1**, with separate builds that correctly use the full flash and PSRAM of each module.

Portuguese guide: [README.pt-BR.md](README.pt-BR.md)

## Supported builds

| Build | Required hardware | PSRAM | Blocklist LittleFS | Safe `blocklist.bin` limit |
|---|---|---:|---:|---:|
| `n8r2` | ESP32-S3-WROOM-1 **N8R2** | 2 MB QSPI | 3.94 MiB | ~3.69 MiB |
| `n16r8` | ESP32-S3-WROOM-1 **N16R8** | 8 MB OPI | 11.94 MiB | ~11.69 MiB |

Both builds keep dual OTA with two 2 MiB application slots. The Bloom filter is allocated in PSRAM when available, while the sorted hash table stays in LittleFS.

> Compatibility note: although the firmware uses the **LittleFS** API, Arduino-ESP32 2.x identifies this partition with the `spiffs` label and subtype. This is intentional and does not mean the filesystem image uses the SPIFFS format.

> Read the marking on the metal module. Do not install the N16R8 image on an N8R2 board or vice versa.

## Arch Linux setup

```bash
chmod +x install_arch.sh scripts/build_release.sh
./install_arch.sh setup
./install_arch.sh udev
```

A logout/login may be required after joining the `uucp` group.

## Select and build firmware

List supported boards:

```bash
./install_arch.sh variants
```

Open the interactive selector:

```bash
./install_arch.sh build
```

Or build directly:

```bash
./install_arch.sh build n16r8
./install_arch.sh build n16r8 family
./install_arch.sh build n8r2
./install_arch.sh build-all
```

Generated images:

```text
release/n16r8/full-flash.bin
release/n8r2/full-flash.bin
```

## Flash from the terminal

```bash
./install_arch.sh flash n16r8 /dev/ttyACM0
./install_arch.sh flash n8r2 /dev/ttyACM0
```

Serial monitor:

```bash
./install_arch.sh monitor /dev/ttyACM0
```

## Web installer with named board choices

```bash
./install_arch.sh build-all
./install_arch.sh serve
```

Open `http://localhost:8000`. The page displays separate **Install N8R2 firmware** and **Install N16R8 firmware** choices.

## Build larger blocklists

Built-in profiles:

```bash
./install_arch.sh blocklist n16r8 --profile standard
./install_arch.sh blocklist n16r8 --profile family
./install_arch.sh blocklist n16r8 --profile aggressive
```

- `standard`: StevenBlack base + HaGeZi Light;
- `family`: standard + HaGeZi NSFW;
- `aggressive`: HaGeZi Ultimate + HaGeZi NSFW.

Use arbitrary TXT files or URLs:

```bash
./install_arch.sh blocklist n16r8 \
  https://raw.githubusercontent.com/hagezi/dns-blocklists/main/domains/light.txt \
  my-custom-list.txt
```

Output:

```text
data/blocklist-n16r8.bin
```

Embed it into the full firmware image:

```bash
./install_arch.sh build n16r8 data/blocklist-n16r8.bin
```

Or upload the generated `.bin` from the device dashboard. Raw TXT files must be converted first.

## First boot

Connect to:

```text
S3AdBlock-Setup
```

Open `http://192.168.4.1`, configure Wi-Fi, then access `http://s3adblock.local`.

Dashboard username: `admin`. The generated password is shown in the captive portal and serial output.

## Tests

```bash
python3 tools/test_build_blocklist.py
python3 tools/test_s3_project.py
```

## Memory configuration

- N8R2 uses `qio_qspi`: QIO flash and QSPI PSRAM.
- N16R8 uses `qio_opi`: QIO flash and OPI PSRAM.
- The merged image uses a DIO/80 MHz ROM-safe boot header.
- PSRAM is used for the Bloom filter; persistent lists are stored in flash/LittleFS.
