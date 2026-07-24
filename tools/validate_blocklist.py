#!/usr/bin/env python3
"""Validate a blocklist.bin header, size and target capacity."""
from __future__ import annotations

import argparse
from pathlib import Path

from build_blocklist import HEADER_SIZE, HASH_BYTES, MAGIC, VERSION
from variants import get_variant


def validate(path: Path, target: str | None = None) -> dict:
    data_size = path.stat().st_size
    with path.open("rb") as handle:
        header = handle.read(HEADER_SIZE)
    if len(header) != HEADER_SIZE:
        raise ValueError("file is smaller than the 20-byte header")
    if header[0:4] != MAGIC:
        raise ValueError("bad magic; expected CADB")
    if header[4] != VERSION:
        raise ValueError(f"unsupported version {header[4]}; expected {VERSION}")
    if header[5] != HASH_BYTES:
        raise ValueError(f"unsupported hash width {header[5]}; expected {HASH_BYTES}")

    num_hashes = int.from_bytes(header[6:10], "little")
    bloom_bits = int.from_bytes(header[10:14], "little")
    bloom_k = header[14]
    expected = HEADER_SIZE + ((bloom_bits + 7) // 8) + num_hashes * HASH_BYTES
    if data_size != expected:
        raise ValueError(f"size mismatch: file={data_size:,}, header expects={expected:,}")

    variant = get_variant(target) if target else None
    if variant and data_size > variant["safe_blocklist_bytes"]:
        raise ValueError(
            f"file is {data_size:,} bytes but {variant['display_name']} safe limit is "
            f"{variant['safe_blocklist_bytes']:,} bytes"
        )
    return {
        "size": data_size,
        "domains": num_hashes,
        "bloom_bits": bloom_bits,
        "bloom_k": bloom_k,
        "target": target,
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("file", type=Path)
    parser.add_argument("--target", choices=("n8r2", "n16r8"))
    args = parser.parse_args()
    try:
        info = validate(args.file, args.target)
    except (OSError, ValueError) as exc:
        raise SystemExit(f"ERROR: {exc}") from exc
    print(f"valid blocklist : {args.file}")
    print(f"domains         : {info['domains']:,}")
    print(f"size            : {info['size']:,} bytes ({info['size']/1024/1024:.2f} MiB)")
    print(f"bloom           : {info['bloom_bits']:,} bits, k={info['bloom_k']}")
    if args.target:
        print(f"target          : {get_variant(args.target)['display_name']}")


if __name__ == "__main__":
    main()
