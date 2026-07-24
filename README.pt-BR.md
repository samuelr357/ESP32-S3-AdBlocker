# 9M2PJU ESP32-S3 AdBlocker — N8R2 e N16R8

Firmware DNS sinkhole para **ESP32-S3 DevKitC-1**, com duas builds separadas que usam corretamente toda a flash e a PSRAM de cada módulo.

## Builds disponíveis

| Build | Hardware correto | PSRAM | LittleFS para listas | Limite seguro de `blocklist.bin` |
|---|---|---:|---:|---:|
| `n8r2` | ESP32-S3-WROOM-1 **N8R2** | 2 MB QSPI | 3,94 MiB | ~3,69 MiB |
| `n16r8` | ESP32-S3-WROOM-1 **N16R8** | 8 MB OPI | 11,94 MiB | ~11,69 MiB |

As duas builds mantêm **OTA duplo**, com dois slots de firmware de 2 MiB. A Bloom filter é carregada na PSRAM e a tabela de hashes permanece no LittleFS.

> Nota de compatibilidade: embora o firmware use a API **LittleFS**, o Arduino-ESP32 2.x identifica essa partição pelo rótulo e subtipo `spiffs`. Isso é intencional e não significa que os arquivos sejam gravados no formato SPIFFS.

> Confira a inscrição metálica do módulo. Não instale N16R8 em N8R2 nem N8R2 em N16R8.

## Instalação no Arch Linux

```bash
chmod +x install_arch.sh scripts/build_release.sh
./install_arch.sh setup
./install_arch.sh udev
```

Após adicionar o usuário ao grupo `uucp`, pode ser necessário fazer logout/login.

### Ver as builds

```bash
./install_arch.sh variants
```

### Build interativa

```bash
./install_arch.sh build
```

O script mostra:

```text
1) n8r2  ESP32-S3 DevKitC-1 N8R2 — 8 MB flash + 2 MB QSPI PSRAM
2) n16r8 ESP32-S3 DevKitC-1 N16R8 — 16 MB flash + 8 MB OPI PSRAM
3) all   Compilar as duas builds
```

### Build direta

```bash
./install_arch.sh build n16r8
./install_arch.sh build n16r8 family
./install_arch.sh build n8r2
./install_arch.sh build-all
```

Os arquivos ficam em:

```text
release/n16r8/full-flash.bin
release/n8r2/full-flash.bin
```

## Gravar pelo terminal

Coloque a placa em modo boot quando necessário: segure `BOOT`, pressione e solte `RESET/EN`, depois solte `BOOT`.

```bash
./install_arch.sh flash n16r8 /dev/ttyACM0
```

ou:

```bash
./install_arch.sh flash n8r2 /dev/ttyACM0
```

Monitor serial:

```bash
./install_arch.sh monitor /dev/ttyACM0
```

Na inicialização o firmware mostra a build, flash, PSRAM e LittleFS detectados:

```text
[hw] build:N16R8 flash-config:16MB psram-config:8MB ...
[fs] LittleFS total:... used:... free:...
[bl] bloom allocated in PSRAM: ... bytes
```

## Instalador web com escolha de placa

Compile as duas versões e inicie o servidor:

```bash
./install_arch.sh build-all
./install_arch.sh serve
```

Abra:

```text
http://localhost:8000
```

A página apresenta dois botões nomeados:

- **Instalar firmware N8R2**;
- **Instalar firmware N16R8**.

O Web Serial exige Chromium/Chrome/Edge/Brave e funciona em HTTPS ou `localhost`.

## Gerar listas maiores

### Perfis prontos

```bash
./install_arch.sh blocklist n16r8 --profile standard
./install_arch.sh blocklist n16r8 --profile family
./install_arch.sh blocklist n16r8 --profile aggressive
```

Perfis:

- `standard`: StevenBlack base + HaGeZi Light;
- `family`: standard + HaGeZi NSFW;
- `aggressive`: HaGeZi Ultimate + HaGeZi NSFW.

A build N16R8 usa por padrão uma Bloom filter de 512 KiB na PSRAM. A N8R2 usa 128 KiB.

### Usar URLs ou arquivos TXT próprios

```bash
./install_arch.sh blocklist n16r8 \
  https://raw.githubusercontent.com/hagezi/dns-blocklists/main/domains/light.txt \
  minha-lista.txt
```

O arquivo será criado em:

```text
data/blocklist-n16r8.bin
```

O gerador aceita:

```text
ads.exemplo.com
tracker.exemplo.com
0.0.0.0 publicidade.exemplo.com
127.0.0.1 telemetria.exemplo.com
```

Ele remove duplicados, normaliza domínios, gera hashes de 40 bits e impede a criação de arquivos acima do limite seguro da build selecionada.

### Compilar a lista personalizada dentro da imagem

```bash
./install_arch.sh build n16r8 data/blocklist-n16r8.bin
```

### Enviar sem recompilar o firmware

No painel do ESP32, use **Blocklist Upload** e envie o `.bin` gerado. O painel não recebe TXT diretamente; primeiro converta com `install_arch.sh blocklist` ou `tools/build_blocklist.py`.

## URLs remotas

A atualização remota do painel precisa apontar para um `blocklist.bin` já convertido, não para TXT bruto:

```text
https://seu-servidor/blocklist.bin
```

## Partições

### N8R2 — 8 MB

```text
app0       2 MiB
app1       2 MiB
LittleFS   3,94 MiB
```

### N16R8 — 16 MB

```text
app0       2 MiB
app1       2 MiB
LittleFS   11,94 MiB
```

## Wi-Fi e painel

Na primeira inicialização, conecte-se a:

```text
S3AdBlock-Setup
```

Abra:

```text
http://192.168.4.1
```

Depois acesse:

```text
http://s3adblock.local
```

Usuário do painel:

```text
admin
```

A senha aleatória aparece no portal inicial e no monitor serial.

## Testes

```bash
python3 tools/test_build_blocklist.py
python3 tools/test_s3_project.py
```

## Observações

- N8R2 usa PSRAM **QSPI** (`qio_qspi`).
- N16R8 usa PSRAM **OPI** (`qio_opi`).
- A flash dos módulos WROOM-1 continua QSPI/QIO.
- A imagem mesclada usa cabeçalho DIO/80 MHz para inicialização segura pelo ROM do ESP32-S3.
- A PSRAM acelera e permite Bloom filters maiores, mas as listas ficam armazenadas na flash/LittleFS.
