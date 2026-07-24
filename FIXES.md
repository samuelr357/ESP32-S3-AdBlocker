# Alterações da versão multi-hardware

- Corrigidas as partições N8R2/N16R8 para o rótulo e subtipo `spiffs`, exigidos pelo Arduino-ESP32 2.x/PlatformIO para montar e gerar imagens LittleFS.
- Removida a imagem universal limitada aos primeiros 4 MB.
- Adicionadas builds separadas para ESP32-S3-WROOM-1 N8R2 e N16R8.
- N8R2 usa 8 MB de flash, 2 MB de PSRAM QSPI e LittleFS de 3,94 MiB.
- N16R8 usa 16 MB de flash, 8 MB de PSRAM OPI e LittleFS de 11,94 MiB.
- Mantidos dois slots OTA de 2 MiB em ambas as builds.
- A Bloom filter agora é alocada preferencialmente na PSRAM.
- O painel exibe variante, PSRAM livre e uso do LittleFS.
- Uploads de blocklist verificam falhas de escrita e espaço insuficiente.
- O gerador de listas ganhou alvos, perfis prontos e validação de capacidade.
- O instalador web apresenta botões separados e nomeados para N8R2 e N16R8.
- O script Arch Linux apresenta um seletor interativo de placa.
- A imagem completa continua usando cabeçalho inicial DIO/80 MHz para evitar o loop `ets_loader.c 78`.
- `boot_app0.bin` continua sendo gravado em `0xe000` para inicialização OTA correta.
