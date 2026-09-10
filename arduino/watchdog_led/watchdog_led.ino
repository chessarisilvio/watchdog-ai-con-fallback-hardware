/*
 * watchdog_led.ino
 * Firmware per Arduino UNO R4 WiFi - LED di stato per "Watchdog AI con Fallback Hardware"
 *
 * Riceve lo stato del watchdog via seriale USB e pilota un LED (onboard oppure
 * esterno, vedi LED_PIN) con i seguenti pattern:
 *
 *   'O' (Ok)     -> LED fisso ACCESO   : llama-stack.service e' attivo
 *   'E' (Errore) -> LED lampeggio veloce : servizio down/OOM, reset PCIe in corso
 *   nessun segnale per oltre SIGNAL_TIMEOUT_MS -> LED lampeggio lento : l'host/
 *                    watchdog non sta inviando segnali (spento, seriale scollegata, ecc.)
 *
 * Protocollo seriale (vedi anche arduino_notify.py nella root del progetto):
 *   - 9600 baud, 8N1
 *   - un singolo carattere ASCII per messaggio: 'O' oppure 'E'
 *   - altri caratteri (es. '\n', '\r') vengono ignorati
 *   - lo script host invia lo stato ad ogni ciclo del watchdog (~30s)
 *
 * NOTA IMPORTANTE: questo firmware NON e' mai stato caricato ne' testato su un
 * Arduino R4 WiFi fisico in questa sessione (nessun hardware disponibile).
 * E' stato verificato solo che compili correttamente con arduino-cli per il
 * target arduino:renesas_uno:unor4wifi. Prima dell'uso reale: caricarlo sulla
 * scheda e validare il comportamento del LED inviando 'O'/'E' da monitor seriale.
 */

#include <Arduino.h>

// Pin del LED di stato. Su Arduino UNO R4 WiFi il LED onboard e' sul pin 13.
// Per usare un LED esterno (es. bicolore rosso/verde), cambiare questo valore
// con il pin a cui e' collegato.
const int LED_PIN = LED_BUILTIN;

const unsigned long SERIAL_BAUD = 9600;
const unsigned long SIGNAL_TIMEOUT_MS = 90000UL; // 90s senza segnali -> stato sconosciuto

const unsigned long BLINK_FAST_MS = 150UL; // lampeggio veloce (stato errore)
const unsigned long BLINK_SLOW_MS = 800UL; // lampeggio lento (nessun segnale dall'host)

enum WatchdogState {
  STATE_OK,
  STATE_ERROR,
  STATE_UNKNOWN
};

WatchdogState currentState = STATE_UNKNOWN;
unsigned long lastSignalMillis = 0;
unsigned long lastBlinkToggleMillis = 0;
bool ledOn = false;

void applyState(WatchdogState state) {
  unsigned long now = millis();

  switch (state) {
    case STATE_OK:
      // LED fisso acceso: servizio ok
      digitalWrite(LED_PIN, HIGH);
      ledOn = true;
      break;

    case STATE_ERROR:
      // Lampeggio veloce: errore/reset in corso
      if (now - lastBlinkToggleMillis >= BLINK_FAST_MS) {
        ledOn = !ledOn;
        digitalWrite(LED_PIN, ledOn ? HIGH : LOW);
        lastBlinkToggleMillis = now;
      }
      break;

    case STATE_UNKNOWN:
    default:
      // Lampeggio lento: nessun segnale ricevuto dall'host entro il timeout
      if (now - lastBlinkToggleMillis >= BLINK_SLOW_MS) {
        ledOn = !ledOn;
        digitalWrite(LED_PIN, ledOn ? HIGH : LOW);
        lastBlinkToggleMillis = now;
      }
      break;
  }
}

void setup() {
  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, LOW);
  Serial.begin(SERIAL_BAUD);
  lastSignalMillis = millis();
  lastBlinkToggleMillis = millis();
}

void loop() {
  if (Serial.available() > 0) {
    char c = (char)Serial.read();
    if (c == 'O') {
      currentState = STATE_OK;
      lastSignalMillis = millis();
    } else if (c == 'E') {
      currentState = STATE_ERROR;
      lastSignalMillis = millis();
    }
    // altri caratteri vengono ignorati
  }

  if (millis() - lastSignalMillis > SIGNAL_TIMEOUT_MS) {
    currentState = STATE_UNKNOWN;
  }

  applyState(currentState);
}
