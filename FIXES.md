# 多硬體版本修正

- 修正 N8R2/N16R8 分割區的標籤與 subtype 設為 `spiffs`，這是 Arduino-ESP32 2.x/PlatformIO 在掛載與生成 LittleFS 映像時所需的設定。
- 移除僅支援前 4 MB 的通用映像。
- 新增 ESP32-S3-WROOM-1 N8R2 與 N16R8 的分離建置版本。
- N8R2 使用 8 MB flash、2 MB QSPI PSRAM，以及 3.94 MiB LittleFS。
- N16R8 使用 16 MB flash、8 MB OPI PSRAM，以及 11.94 MiB LittleFS。
- 兩個建置版本都保留兩個 2 MiB 的 OTA slot。
- Bloom filter 現在優先分配到 PSRAM。
- 儀表板會顯示變體、可用 PSRAM 以及 LittleFS 使用量。
- blocklist 上傳會檢查寫入失敗與空間不足問題。
- 列表生成器新增目標、預設設定檔與容量驗證。
- 網頁安裝程式為 N8R2 和 N16R8 提供分開命名的按鈕。
- Arch Linux 腳本新增互動式板型選擇器。
- 完整映像仍保留 DIO/80 MHz 的啟動標頭，以避免 `ets_loader.c 78` 迴圈。
- `boot_app0.bin` 仍寫入 `0xe000`，以確保 OTA 正確啟動。
