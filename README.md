# 9M2PJU ESP32-S3 AdBlocker — N8R2 和 N16R8

用於 **ESP32-S3 DevKitC-1** 的 DNS sinkhole 韌體，提供分離的建置版本，可正確使用每塊模組的完整 flash 和 PSRAM。

繁體中文說明：本文件為繁體中文版本。
原始葡萄牙語版本保留於 [README.pt-BR.md](README.pt-BR.md)。

## 可用建置版本

| 建置版本 | 需要的硬體 | PSRAM | Blocklist LittleFS | 安全的 `blocklist.bin` 上限 |
|---|---|---:|---:|---:|
| `n8r2` | ESP32-S3-WROOM-1 **N8R2** | 2 MB QSPI | 3.94 MiB | ~3.69 MiB |
| `n16r8` | ESP32-S3-WROOM-1 **N16R8** | 8 MB OPI | 11.94 MiB | ~11.69 MiB |

兩個建置版本都保留雙 OTA，擁有兩個 2 MiB 的應用程式槽位。Bloom filter 會在可用時配置在 PSRAM，而排序後的雜湊表則保留在 LittleFS。

> 相容性說明：雖然韌體使用的是 **LittleFS** API，但 Arduino-ESP32 2.x 會用 `spiffs` 標籤與 subtype 來識別這個分割區。這是刻意設計，不代表檔案系統映像實際使用 SPIFFS 格式。

> 請仔細確認模組金屬標記。不要將 N16R8 映像安裝到 N8R2 板子，反之亦然。

## Arch Linux 設定

```bash
chmod +x install_arch.sh scripts/build_release.sh
./install_arch.sh setup
./install_arch.sh udev
```

加入 `uucp` 群組後，可能需要重新登入／登出。

## 選擇並建置韌體

列出支援的開發板：

```bash
./install_arch.sh variants
```

開啟互動選單：

```bash
./install_arch.sh build
```

或直接建置：

```bash
./install_arch.sh build n16r8
./install_arch.sh build n16r8 family
./install_arch.sh build n8r2
./install_arch.sh build-all
```

產生的映像檔：

```text
release/n16r8/full-flash.bin
release/n8r2/full-flash.bin
```

## 透過終端機燒錄

```bash
./install_arch.sh flash n16r8 /dev/ttyACM0
./install_arch.sh flash n8r2 /dev/ttyACM0
```

序列埠監控：

```bash
./install_arch.sh monitor /dev/ttyACM0
```

## 網頁安裝程式（可選擇板型）

```bash
./install_arch.sh build-all
./install_arch.sh serve
```

開啟 `http://localhost:8000`。頁面會顯示分別的 **Install N8R2 firmware** 及 **Install N16R8 firmware** 選項。

## 建置更大的 blocklist

內建設定檔：

```bash
./install_arch.sh blocklist n16r8 --profile standard
./install_arch.sh blocklist n16r8 --profile family
./install_arch.sh blocklist n16r8 --profile aggressive
```

- `standard`：StevenBlack 基底 + HaGeZi Light；
- `family`：standard + HaGeZi NSFW；
- `aggressive`：HaGeZi Ultimate + HaGeZi NSFW。

可使用任意 TXT 檔案或 URL：

```bash
./install_arch.sh blocklist n16r8 \
  https://raw.githubusercontent.com/hagezi/dns-blocklists/main/domains/light.txt \
  my-custom-list.txt
```

輸出：

```text
data/blocklist-n16r8.bin
```

將其嵌入完整韌體映像：

```bash
./install_arch.sh build n16r8 data/blocklist-n16r8.bin
```

或從裝置控制台上傳產生的 `.bin`。原始 TXT 檔必須先轉換成 blocklist。

## 首次開機

連線到：

```text
S3AdBlock-Setup
```

開啟 `http://192.168.4.1`，設定 Wi‑Fi，之後再存取 `http://s3adblock.local`。

控制台使用者名稱：`admin`。隨機密碼會顯示在認證入口頁與序列埠輸出中。

## 測試

```bash
python3 tools/test_build_blocklist.py
python3 tools/test_s3_project.py
```

## 記憶體配置

- N8R2 使用 `qio_qspi`：QIO flash 與 QSPI PSRAM。
- N16R8 使用 `qio_opi`：QIO flash 與 OPI PSRAM。
- 合併後的映像檔會使用 DIO/80 MHz 的 ROM 安全啟動標頭。
- PSRAM 用於 Bloom filter；持久化列表則存放在 flash/LittleFS。
