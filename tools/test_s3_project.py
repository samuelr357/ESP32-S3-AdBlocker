#!/usr/bin/env python3
"""Static consistency checks for N8R2/N16R8 builds and web installers."""
from __future__ import annotations

import csv
import json
from pathlib import Path

from variants import VARIANTS

ROOT = Path(__file__).resolve().parents[1]


def check(condition: bool, message: str) -> None:
    if not condition:
        raise AssertionError(message)
    print(f"PASS: {message}")


def parse_size(text: str) -> int:
    return int(text.strip(), 0)


def read_partitions(path: Path) -> list[dict]:
    rows = []
    with path.open() as handle:
        for row in csv.reader(line for line in handle if not line.lstrip().startswith("#")):
            if not row or len(row) < 5:
                continue
            rows.append({
                "name": row[0].strip(),
                "type": row[1].strip(),
                "subtype": row[2].strip(),
                "offset": parse_size(row[3]),
                "size": parse_size(row[4]),
            })
    return rows


def main() -> None:
    pio = (ROOT / "platformio.ini").read_text()
    check("default_envs = n16r8" in pio, "N16R8 is the explicit default build")
    check("[env:n8r2]" in pio and "[env:n16r8]" in pio, "both hardware environments exist")
    check("ARDUINO_USB_CDC_ON_BOOT=1" in pio, "USB CDC is enabled")
    check("board_build.flash_mode = qio" in pio, "firmware uses QIO flash mode")
    check("board_build.f_flash = 80000000L" in pio, "firmware uses 80 MHz flash")

    expected_memory = {"n8r2": "qio_qspi", "n16r8": "qio_opi"}
    for key, variant in VARIANTS.items():
        board_path = ROOT / "boards" / f"esp32-s3-devkitc-1-{key}.json"
        board = json.loads(board_path.read_text())
        check(board["build"]["arduino"]["memory_type"] == expected_memory[key],
              f"{key.upper()} has the correct flash/PSRAM memory type")
        check("-DBOARD_HAS_PSRAM" in board["build"]["extra_flags"],
              f"{key.upper()} enables PSRAM")
        check(board["upload"]["flash_size"] == variant["flash_size"],
              f"{key.upper()} board flash size matches variant metadata")

        partitions = read_partitions(ROOT / variant["partition_file"])
        littlefs = next(row for row in partitions if row["name"] == "spiffs")
        app_slots = [row for row in partitions if row["type"] == "app"]
        check(len(app_slots) == 2 and all(row["size"] == 0x200000 for row in app_slots),
              f"{key.upper()} keeps two 2 MiB OTA slots")
        check(littlefs["subtype"] == "spiffs",
              f"{key.upper()} uses the Arduino-ESP32 2.x-compatible SPIFFS partition subtype for LittleFS")
        check(littlefs["offset"] == variant["littlefs_offset"],
              f"{key.upper()} LittleFS offset matches metadata")
        check(littlefs["size"] == variant["littlefs_size"],
              f"{key.upper()} LittleFS size matches metadata")
        check(littlefs["offset"] + littlefs["size"] == variant["flash_bytes"],
              f"{key.upper()} partition table fills the physical flash exactly")

        manifest = json.loads((ROOT / "docs" / variant["manifest"]).read_text())
        build = manifest["builds"][0]
        check(build["chipFamily"] == "ESP32-S3", f"{key.upper()} manifest targets ESP32-S3")
        check(build["parts"] == [{"path": variant["firmware_path"], "offset": 0}],
              f"{key.upper()} manifest uses its own full-flash image")

    release_script = (ROOT / "scripts/build_release.sh").read_text()
    check('TARGETS=(n8r2 n16r8)' in release_script, "release script can build both variants")
    check('--flash_mode dio' in release_script, "merged images use ROM-safe DIO header")
    check('"$fs_offset" "$release_dir/blocklist-fs.bin"' in release_script,
          "LittleFS is merged at the selected variant offset")

    install_script = (ROOT / "install_arch.sh").read_text()
    check("Selecione a placa/firmware" in install_script, "Arch build command has an interactive board selector")
    check("flash n16r8 /dev/ttyACM0" in install_script, "flash command identifies the hardware variant")

    main_cpp = (ROOT / "src/main.cpp").read_text()
    check("MALLOC_CAP_SPIRAM" in main_cpp and "psramFound()" in main_cpp,
          "Bloom filter prefers external PSRAM")
    check("DEVICE_VARIANT" in main_cpp, "firmware reports its compiled hardware variant")
    check('WiFi.softAP("S3AdBlock-Setup")' in main_cpp, "captive portal is configured")

    html = (ROOT / "docs/index.html").read_text()
    check("manifest-n8r2.json" in html and "manifest-n16r8.json" in html,
          "web installer presents named N8R2 and N16R8 choices")

    print("\nAll ESP32-S3 multi-variant static checks passed.")


if __name__ == "__main__":
    main()
