# Watchdog AI con Fallback Hardware

## Descrizione
Estendi il watchdog systemd esistente con un loop di controllo che, in caso di crash o OOM della P40, triggera uno script bash per resettare le linee PCIe via software, riavviare il servizio llama-stack e inviare report via Telegram. Integra un LED stato su Arduino R4 WiFi per monitoraggio fisico.

## Architettura
- watchdog_loop.sh: loop di monitoraggio del servizio llama-stack.service
- reset_pcie.sh: reset PCIe della GPU P40 e riavvio servizio
- notify_telegram.sh: invio notifiche Telegram (variabili d'ambiente)
- arduino/: sketch per Arduino R4 WiFi (LED stato)

## Installazione
1. Clonare o copiare la directory nel percorso desiderato.
2. Assicurarsi di avere i permessi di esecuzione sugli script:
   chmod +x watchdog_loop.sh reset_pcie.sh notify_telegram.sh
3. Impostare le variabili d'ambiente TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID, PCIE_BUS (es. in un file .env o esportandole).
4. (Opzionale) Configurare il servizio systemd per avviare watchdog_loop.sh all'avvio.

## Uso
- Avviare manualmente: ./watchdog_loop.sh
- Per testare: simulare un crash del servizio llama-stack.service e verificare il reset e la notifica.
- Il loop controlla ogni 30 secondi (personalizzabile nello script).

## Esempi
```bash
export TELEGRAM_BOT_TOKEN=123456:ABCDEF
export TELEGRAM_CHAT_ID=987654321
export PCIE_BUS=01:00.0
./watchdog_loop.sh
```

## Stato
✅ COMPLETATO — 2026-06-17
Tutte le fasi implementate: struttura, watchdog loop, reset PCIe, notifica Telegram.