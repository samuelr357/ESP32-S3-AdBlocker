#!/usr/bin/env python3
"""Single source of truth for supported ESP32-S3 hardware variants."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

VARIANTS = {
    "n8r2": {
        "key": "n8r2",
        "environment": "n8r2",
        "display_name": "ESP32-S3 DevKitC-1 N8R2",
        "description": "8 MB flash + 2 MB QSPI PSRAM",
        "flash_size": "8MB",
        "flash_bytes": 0x800000,
        "psram_bytes": 2 * 1024 * 1024,
        "psram_type": "QSPI",
        "partition_file": "partitions_n8r2.csv",
        "littlefs_offset": 0x410000,
        "littlefs_size": 0x3F0000,
        "safe_blocklist_bytes": 0x3F0000 - 256 * 1024,
        "default_bloom_bits": 1 << 20,
        "manifest": "manifest-n8r2.json",
        "firmware_path": "firmware/n8r2/full-flash.bin",
    },
    "n16r8": {
        "key": "n16r8",
        "environment": "n16r8",
        "display_name": "ESP32-S3 DevKitC-1 N16R8",
        "description": "16 MB flash + 8 MB OPI PSRAM",
        "flash_size": "16MB",
        "flash_bytes": 0x1000000,
        "psram_bytes": 8 * 1024 * 1024,
        "psram_type": "OPI",
        "partition_file": "partitions_n16r8.csv",
        "littlefs_offset": 0x410000,
        "littlefs_size": 0xBF0000,
        "safe_blocklist_bytes": 0xBF0000 - 256 * 1024,
        "default_bloom_bits": 4 << 20,
        "manifest": "manifest-n16r8.json",
        "firmware_path": "firmware/n16r8/full-flash.bin",
    },
}


def human_bytes(value: int) -> str:
    return f"{value / 1024 / 1024:.2f} MiB"


def get_variant(key: str) -> dict:
    try:
        return VARIANTS[key.lower()]
    except KeyError as exc:
        raise SystemExit(f"Unknown variant: {key}. Available: {', '.join(VARIANTS)}") from exc


def main() -> None:
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("list")
    p_get = sub.add_parser("get")
    p_get.add_argument("variant")
    p_get.add_argument("field")

    p_json = sub.add_parser("json")
    p_json.add_argument("variant", nargs="?")

    args = parser.parse_args()
    if args.command == "list":
        for index, item in enumerate(VARIANTS.values(), start=1):
            print(
                f"{index}) {item['key']:<6} {item['display_name']} — {item['description']} — "
                f"LittleFS {human_bytes(item['littlefs_size'])}"
            )
    elif args.command == "get":
        value = get_variant(args.variant)[args.field]
        if isinstance(value, int):
            print(value)
        else:
            print(value)
    elif args.command == "json":
        value = get_variant(args.variant) if args.variant else VARIANTS
        print(json.dumps(value, indent=2))


if __name__ == "__main__":
    main()
