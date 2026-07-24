#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

PIO_BIN="${PIO_BIN:-pio}"
PYTHON_BIN="${PYTHON_BIN:-python3}"
TARGET="${1:-all}"
BLOCKLIST_PROFILE="${BLOCKLIST_PROFILE:-standard}"
BLOCKLIST_FILE="${BLOCKLIST_FILE:-}"

if [[ "$PIO_BIN" == */* && -x "$(dirname "$PIO_BIN")/python" ]]; then
  PYTHON_BIN="$(dirname "$PIO_BIN")/python"
fi
if ! command -v "$PIO_BIN" >/dev/null 2>&1; then
  echo "Erro: PlatformIO não encontrado. Execute ./install_arch.sh setup" >&2
  exit 1
fi

case "$TARGET" in
  all) TARGETS=(n8r2 n16r8) ;;
  n8r2|n16r8) TARGETS=("$TARGET") ;;
  *) echo "Alvo inválido: $TARGET. Use n8r2, n16r8 ou all." >&2; exit 2 ;;
esac

if [[ ! -f src/secrets.h ]]; then
  cp src/secrets.example.h src/secrets.h
  echo "Criado src/secrets.h; o Wi-Fi será configurado pelo portal cativo."
fi

mkdir -p data/generated release docs/firmware
ORIGINAL_BLOCKLIST=""
if [[ -f data/blocklist.bin ]]; then
  ORIGINAL_BLOCKLIST="$(mktemp)"
  cp data/blocklist.bin "$ORIGINAL_BLOCKLIST"
fi
restore_blocklist() {
  if [[ -n "$ORIGINAL_BLOCKLIST" && -f "$ORIGINAL_BLOCKLIST" ]]; then
    cp "$ORIGINAL_BLOCKLIST" data/blocklist.bin
    rm -f "$ORIGINAL_BLOCKLIST"
  fi
}
trap restore_blocklist EXIT

echo "==> Executando testes"
"$PYTHON_BIN" tools/test_build_blocklist.py
"$PYTHON_BIN" tools/test_s3_project.py

ESPTOOL="$(find "${PLATFORMIO_CORE_DIR:-$HOME/.platformio}/packages" -type f -path '*/tool-esptoolpy/esptool.py' 2>/dev/null | head -n 1 || true)"
BOOT_APP0="$(find "${PLATFORMIO_CORE_DIR:-$HOME/.platformio}/packages/framework-arduinoespressif32" -type f -path '*/tools/partitions/boot_app0.bin' 2>/dev/null | head -n 1 || true)"

for variant in "${TARGETS[@]}"; do
  display_name="$($PYTHON_BIN tools/variants.py get "$variant" display_name)"
  flash_size="$($PYTHON_BIN tools/variants.py get "$variant" flash_size)"
  fs_offset="$($PYTHON_BIN tools/variants.py get "$variant" littlefs_offset)"
  env_name="$($PYTHON_BIN tools/variants.py get "$variant" environment)"
  build_dir=".pio/build/$env_name"
  release_dir="release/$variant"
  docs_dir="docs/firmware/$variant"
  generated_list="data/generated/$variant/blocklist.bin"

  mkdir -p "$(dirname "$generated_list")" "$release_dir" "$docs_dir"
  echo
  echo "============================================================"
  echo "==> Build: $display_name"
  echo "============================================================"

  if [[ -n "$BLOCKLIST_FILE" ]]; then
    if [[ ! -f "$BLOCKLIST_FILE" ]]; then
      echo "Blocklist personalizada não encontrada: $BLOCKLIST_FILE" >&2
      exit 1
    fi
    cp "$BLOCKLIST_FILE" "$generated_list"
    echo "==> Usando blocklist personalizada: $BLOCKLIST_FILE"
  else
    echo "==> Gerando blocklist '$BLOCKLIST_PROFILE' para $variant"
    if ! "$PYTHON_BIN" tools/build_blocklist.py --target "$variant" --profile "$BLOCKLIST_PROFILE" "$generated_list"; then
      if [[ -n "$ORIGINAL_BLOCKLIST" && -f "$ORIGINAL_BLOCKLIST" ]]; then
        echo "AVISO: não foi possível atualizar as fontes; usando a blocklist incluída no projeto." >&2
        cp "$ORIGINAL_BLOCKLIST" "$generated_list"
      else
        echo "Erro: geração da blocklist falhou e não existe lista local de fallback." >&2
        exit 1
      fi
    fi
  fi
  "$PYTHON_BIN" tools/validate_blocklist.py --target "$variant" "$generated_list"
  cp "$generated_list" data/blocklist.bin

  echo "==> Compilando firmware ($env_name)"
  "$PIO_BIN" run -e "$env_name"

  echo "==> Gerando LittleFS"
  "$PIO_BIN" run -e "$env_name" -t buildfs

  if [[ -z "$ESPTOOL" ]]; then
    ESPTOOL="$(find "${PLATFORMIO_CORE_DIR:-$HOME/.platformio}/packages" -type f -path '*/tool-esptoolpy/esptool.py' 2>/dev/null | head -n 1 || true)"
  fi
  if [[ -z "$BOOT_APP0" ]]; then
    BOOT_APP0="$(find "${PLATFORMIO_CORE_DIR:-$HOME/.platformio}/packages/framework-arduinoespressif32" -type f -path '*/tools/partitions/boot_app0.bin' 2>/dev/null | head -n 1 || true)"
  fi
  [[ -n "$ESPTOOL" ]] || { echo "esptool.py não encontrado." >&2; exit 1; }
  [[ -n "$BOOT_APP0" ]] || { echo "boot_app0.bin não encontrado." >&2; exit 1; }

  cp "$build_dir/firmware.bin" "$release_dir/firmware.bin"
  cp "$build_dir/bootloader.bin" "$release_dir/bootloader.bin"
  cp "$build_dir/partitions.bin" "$release_dir/partitions.bin"
  cp "$build_dir/littlefs.bin" "$release_dir/blocklist-fs.bin"
  cp "$generated_list" "$release_dir/blocklist.bin"

  ESPTOOL_HELP="$($PYTHON_BIN "$ESPTOOL" --help 2>&1 || true)"
  if grep -q 'merge-bin' <<<"$ESPTOOL_HELP"; then MERGE_COMMAND="merge-bin"; else MERGE_COMMAND="merge_bin"; fi

  echo "==> Mesclando imagem completa $flash_size"
  "$PYTHON_BIN" "$ESPTOOL" --chip esp32s3 "$MERGE_COMMAND" \
    -o "$release_dir/full-flash.bin" \
    --flash_mode dio \
    --flash_freq 80m \
    --flash_size "$flash_size" \
    0x0000 "$release_dir/bootloader.bin" \
    0x8000 "$release_dir/partitions.bin" \
    0xe000 "$BOOT_APP0" \
    0x10000 "$release_dir/firmware.bin" \
    "$fs_offset" "$release_dir/blocklist-fs.bin"

  cp "$release_dir/full-flash.bin" "$docs_dir/full-flash.bin"
  echo "==> Concluído: $release_dir/full-flash.bin"
  ls -lh "$release_dir/firmware.bin" "$release_dir/blocklist.bin" "$release_dir/blocklist-fs.bin" "$release_dir/full-flash.bin"
done

echo
echo "Build concluído. Execute ./install_arch.sh serve para abrir o instalador web."
