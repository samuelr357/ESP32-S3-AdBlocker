#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"
VENV="$ROOT_DIR/.venv"
PIO="$VENV/bin/pio"
PY="$VENV/bin/python"

usage() {
  cat <<'TXT'
Uso: ./install_arch.sh COMANDO [argumentos]

Comandos:
  setup                              Instala dependências e PlatformIO
  udev                               Instala regras USB/serial
  variants                           Mostra as builds disponíveis
  build [ALVO] [PERFIL|lista.bin]       Compila; perfis: standard, family, aggressive
  build-all                          Compila N8R2 e N16R8
  blocklist ALVO [opções/fontes]      Gera data/blocklist-ALVO.bin
  validate-list ALVO ARQUIVO          Valida formato e limite da lista
  serve                              Abre o instalador em http://localhost:8000
  flash [ALVO] PORTA                 Apaga e grava a build escolhida
  monitor PORTA                      Monitor serial em 115200 baud
  all [ALVO]                         Executa setup e build

Exemplos:
  ./install_arch.sh variants
  ./install_arch.sh build                 # menu interativo
  ./install_arch.sh build n16r8
  ./install_arch.sh build n16r8 family
  ./install_arch.sh build n8r2 minha-lista.bin
  ./install_arch.sh blocklist n16r8 --profile family
  ./install_arch.sh blocklist n16r8 URL1 URL2 lista-local.txt
  ./install_arch.sh flash n16r8 /dev/ttyACM0
  ./install_arch.sh serve
TXT
}

ensure_python() {
  [[ -x "$PY" ]] || { echo "Ambiente não instalado. Execute: ./install_arch.sh setup" >&2; exit 1; }
}
ensure_pio() {
  [[ -x "$PIO" ]] || { echo "PlatformIO não instalado. Execute: ./install_arch.sh setup" >&2; exit 1; }
}

show_variants() {
  python3 tools/variants.py list
}

select_variant() {
  local choice
  echo "Selecione a placa/firmware:" >&2
  show_variants >&2
  echo "3) all    Compilar as duas builds" >&2
  read -r -p "Opção [1-3]: " choice
  case "$choice" in
    1|n8r2|N8R2) echo n8r2 ;;
    2|n16r8|N16R8) echo n16r8 ;;
    3|all|ALL) echo all ;;
    *) echo "Opção inválida." >&2; return 1 ;;
  esac
}

setup_arch() {
  echo "==> Instalando dependências no Arch Linux"
  sudo pacman -S --needed --noconfirm python python-pip git base-devel
  if [[ -d "$VENV" && ! -x "$PY" ]]; then
    echo "==> Removendo ambiente virtual quebrado/incompatível"
    rm -rf "$VENV"
  fi
  [[ -x "$PY" ]] || python -m venv "$VENV"
  "$PY" -m pip install --upgrade pip wheel platformio
  "$PIO" --version
}

install_udev() {
  echo "==> Instalando regras udev"
  sudo tee /etc/udev/rules.d/99-esp32-devkit.rules >/dev/null <<'RULES'
SUBSYSTEM=="tty", ATTRS{idVendor}=="303a", MODE="0660", GROUP="uucp", TAG+="uaccess"
SUBSYSTEM=="usb", ATTR{idVendor}=="303a", MODE="0660", GROUP="uucp", TAG+="uaccess"
SUBSYSTEM=="tty", ATTRS{idVendor}=="10c4", MODE="0660", GROUP="uucp", TAG+="uaccess"
SUBSYSTEM=="tty", ATTRS{idVendor}=="1a86", MODE="0660", GROUP="uucp", TAG+="uaccess"
RULES
  sudo usermod -aG uucp "$USER" || true
  sudo udevadm control --reload-rules
  sudo udevadm trigger
  echo "Desconecte/reconecte a placa. Faça logout/login se o grupo uucp ainda não aparecer."
}

build_project() {
  ensure_pio
  local target="${1:-}"
  local list_arg="${2:-}"
  [[ -n "$target" ]] || target="$(select_variant)"
  case "$target" in n8r2|n16r8|all) ;; *) echo "Alvo inválido: $target" >&2; exit 2;; esac
  case "$list_arg" in
    standard|family|aggressive)
      BLOCKLIST_PROFILE="$list_arg" PLATFORMIO_CORE_DIR="${PLATFORMIO_CORE_DIR:-$HOME/.platformio}" \
        PIO_BIN="$PIO" PYTHON_BIN="$PY" ./scripts/build_release.sh "$target"
      ;;
    "")
      PLATFORMIO_CORE_DIR="${PLATFORMIO_CORE_DIR:-$HOME/.platformio}" \
        PIO_BIN="$PIO" PYTHON_BIN="$PY" ./scripts/build_release.sh "$target"
      ;;
    *)
      BLOCKLIST_FILE="$list_arg" PLATFORMIO_CORE_DIR="${PLATFORMIO_CORE_DIR:-$HOME/.platformio}" \
        PIO_BIN="$PIO" PYTHON_BIN="$PY" ./scripts/build_release.sh "$target"
      ;;
  esac
}

build_blocklist() {
  ensure_python
  local target="${1:-}"
  [[ "$target" == n8r2 || "$target" == n16r8 ]] || { echo "Use: blocklist n8r2|n16r8 [opções/fontes]" >&2; exit 2; }
  shift || true
  local out="data/blocklist-$target.bin"
  "$PY" tools/build_blocklist.py --target "$target" "$out" "$@"
  echo "Arquivo pronto: $out"
  echo "Envie-o no painel web ou compile-o com: ./install_arch.sh build $target $out"
}

serve_web() {
  ensure_python
  echo "Abra no Chromium: http://localhost:8000"
  "$PY" -m http.server 8000 --directory docs
}

find_esptool() {
  find "${PLATFORMIO_CORE_DIR:-$HOME/.platformio}/packages" -type f -path '*/tool-esptoolpy/esptool.py' 2>/dev/null | head -n 1
}

flash_full() {
  ensure_pio
  local target="${1:-}"
  local port="${2:-}"
  if [[ "$target" == /dev/* ]]; then port="$target"; target=""; fi
  [[ -n "$target" ]] || target="$(select_variant)"
  [[ "$target" != all ]] || { echo "Escolha uma placa específica para gravar." >&2; exit 2; }
  [[ -n "$port" ]] || { echo "Informe a porta, ex.: ./install_arch.sh flash n16r8 /dev/ttyACM0" >&2; exit 1; }
  local image="release/$target/full-flash.bin"
  [[ -f "$image" ]] || { echo "Imagem ausente: $image. Execute build $target." >&2; exit 1; }
  local flash_size esptool help erase_cmd write_cmd
  flash_size="$($PY tools/variants.py get "$target" flash_size)"
  esptool="$(find_esptool)"
  [[ -n "$esptool" ]] || { echo "esptool.py não encontrado." >&2; exit 1; }
  help="$($PY "$esptool" --help 2>&1 || true)"
  if grep -q 'erase-flash' <<<"$help"; then erase_cmd=erase-flash; write_cmd=write-flash; else erase_cmd=erase_flash; write_cmd=write_flash; fi
  "$PY" "$esptool" --chip esp32s3 --port "$port" "$erase_cmd"
  "$PY" "$esptool" --chip esp32s3 --port "$port" --baud 460800 "$write_cmd" \
    --flash_mode dio --flash_freq 80m --flash_size "$flash_size" 0x0 "$image"
  echo "Gravação concluída: $target"
}

monitor_serial() {
  ensure_pio
  local port="${1:-}"
  [[ -n "$port" ]] || { echo "Informe a porta." >&2; exit 1; }
  "$PIO" device monitor --port "$port" --baud 115200
}

cmd="${1:-}"
case "$cmd" in
  setup) setup_arch ;;
  udev) install_udev ;;
  variants) show_variants ;;
  build) build_project "${2:-}" "${3:-}" ;;
  build-all) build_project all ;;
  blocklist) shift; build_blocklist "$@" ;;
  validate-list) ensure_python; "$PY" tools/validate_blocklist.py --target "${2:-}" "${3:-}" ;;
  serve) serve_web ;;
  flash) flash_full "${2:-}" "${3:-}" ;;
  monitor) monitor_serial "${2:-}" ;;
  all) setup_arch; build_project "${2:-}" ;;
  -h|--help|help|"") usage ;;
  *) echo "Comando desconhecido: $cmd" >&2; usage; exit 1 ;;
esac
