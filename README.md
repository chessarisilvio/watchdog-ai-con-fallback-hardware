# Watchdog AI con Fallback Hardware

## Descrizione
Estendi il watchdog systemd esistente con un loop di controllo che, in caso di crash o OOM della P40, triggera uno script bash per resettare le linee PCIe via software, riavviare il servizio llama-stack e inviare report via Telegram. Integra opzionalmente un LED di stato su Arduino UNO R4 WiFi per monitoraggio fisico.

## Architettura
- watchdog_loop.sh: loop di monitoraggio del servizio llama-stack.service
- reset_pcie.sh: reset PCIe della GPU P40 e riavvio servizio
- notify_telegram.sh: invio notifiche Telegram (variabili d'ambiente)
- arduino_notify.py: invia via seriale USB lo stato corrente all'Arduino (componente opzionale, best-effort: se l'hardware non è collegato non blocca il watchdog)
- arduino/watchdog_led/watchdog_led.ino: firmware per Arduino UNO R4 WiFi che pilota il LED di stato

## Componente hardware: LED di stato su Arduino UNO R4 WiFi

### Protocollo seriale
- Porta seriale USB, 9600 baud, 8N1
- L'host invia un singolo carattere ASCII ad ogni ciclo del watchdog (~30s):
  - `O` → stato ok (llama-stack.service attivo)
  - `E` → stato errore (servizio down/OOM, reset PCIe in corso)
- Se l'Arduino non riceve alcun segnale per più di 90s, entra autonomamente in uno stato "sconosciuto" (host non raggiungibile/spento)

### Pattern LED (LED_BUILTIN, pin 13, o LED esterno su pin configurabile nello sketch)
- Ok → LED fisso acceso
- Errore → LED lampeggiante veloce (~150ms)
- Nessun segnale dall'host (timeout 90s) → LED lampeggiante lento (~800ms)

### Configurazione lato host
Variabili d'ambiente lette da `arduino_notify.py` (nessun default per la porta: se non impostata, la notifica LED viene saltata):
```bash
export ARDUINO_SERIAL_PORT=/dev/ttyACM0
export ARDUINO_SERIAL_BAUD=9600   # opzionale, default 9600
```

## Installazione
1. Clonare o copiare la directory nel percorso desiderato.
2. Assicurarsi di avere i permessi di esecuzione sugli script:
   chmod +x watchdog_loop.sh reset_pcie.sh notify_telegram.sh arduino_notify.py
3. Impostare le variabili d'ambiente TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID, PCIE_BUS (es. in un file .env o esportandole).
4. (Opzionale, solo se si usa il LED fisico) Impostare ARDUINO_SERIAL_PORT e ARDUINO_SERIAL_BAUD, e caricare `arduino/watchdog_led/watchdog_led.ino` sull'Arduino UNO R4 WiFi tramite Arduino IDE o `arduino-cli` (FQBN: `arduino:renesas_uno:unor4wifi`).
5. (Opzionale) Configurare il servizio systemd per avviare watchdog_loop.sh all'avvio.

## Uso
- Avviare manualmente: ./watchdog_loop.sh
- Per testare: simulare un crash del servizio llama-stack.service e verificare il reset e la notifica.
- Il loop controlla ogni 30 secondi (personalizzabile nello script).

## Esempi
```bash
export TELEGRAM_BOT_TOKEN=123456:ABCDEF
export TELEGRAM_CHAT_ID=987654321
export PCIE_BUS=04:00.0
export ARDUINO_SERIAL_PORT=/dev/ttyACM0  # opzionale, solo se il LED fisico è collegato
./watchdog_loop.sh
```

## Stato
Software (watchdog_loop.sh, reset_pcie.sh, notify_telegram.sh, arduino_notify.py): implementato, verificato con `bash -n` / `python3 -m py_compile` e con un'esecuzione di prova del loop in ambiente isolato.

Firmware Arduino (arduino/watchdog_led/watchdog_led.ino): implementato e **compilato con successo tramite `arduino-cli`** per il target `arduino:renesas_uno:unor4wifi`. **NON è mai stato caricato né testato su un Arduino UNO R4 WiFi fisico** — non era disponibile hardware in questa sessione. Prima dell'uso reale: caricare lo sketch sulla scheda e validare il comportamento del LED inviando manualmente `O`/`E` da un monitor seriale.