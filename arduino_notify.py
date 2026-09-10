#!/usr/bin/env python3
"""
arduino_notify.py - Invia lo stato del watchdog al LED su Arduino UNO R4 WiFi.

Apre la porta seriale USB verso l'Arduino (vedi arduino/watchdog_led/watchdog_led.ino)
e invia un singolo carattere ASCII che rappresenta lo stato corrente:

    O -> ok (llama-stack.service attivo)
    E -> errore (servizio down/OOM, reset PCIe in corso)

Il componente Arduino e' OPZIONALE: se la porta seriale non e' configurata, non
esiste, o l'invio fallisce per qualunque motivo, lo script stampa un avviso su
stderr ed esce con codice 0, in modo da non interrompere mai il watchdog
principale (watchdog_loop.sh) in assenza dell'hardware.

Variabili d'ambiente (usate come default se i relativi argomenti CLI non sono
passati):
    ARDUINO_SERIAL_PORT  - es. /dev/ttyACM0 (nessun default: se non impostata
                            e non passata via --port, lo script non fa nulla)
    ARDUINO_SERIAL_BAUD  - default 9600, deve combaciare con il firmware

Uso:
    python3 arduino_notify.py --status ok
    python3 arduino_notify.py --status error --port /dev/ttyACM0 --baud 9600

NOTA: questo script non e' mai stato testato contro un Arduino R4 WiFi fisico
in questa sessione (nessun hardware disponibile). E' stata verificata solo la
correttezza sintattica (python3 -m py_compile) e la logica di apertura/chiusura
della porta seriale tramite pyserial.
"""

import argparse
import os
import sys

STATUS_TO_BYTE = {
    "ok": b"O",
    "error": b"E",
}

DEFAULT_BAUD = 9600
SERIAL_TIMEOUT_SECONDS = 2


def parse_args(argv):
    parser = argparse.ArgumentParser(
        description="Invia lo stato del watchdog al LED su Arduino UNO R4 WiFi via seriale."
    )
    parser.add_argument(
        "--status",
        required=True,
        choices=sorted(STATUS_TO_BYTE.keys()),
        help="Stato da inviare: ok oppure error",
    )
    parser.add_argument(
        "--port",
        default=os.environ.get("ARDUINO_SERIAL_PORT"),
        help="Porta seriale dell'Arduino (default: variabile ARDUINO_SERIAL_PORT)",
    )
    parser.add_argument(
        "--baud",
        type=int,
        default=int(os.environ.get("ARDUINO_SERIAL_BAUD", DEFAULT_BAUD)),
        help="Baud rate seriale (default: variabile ARDUINO_SERIAL_BAUD o 9600)",
    )
    return parser.parse_args(argv)


def main(argv):
    args = parse_args(argv)

    if not args.port:
        print(
            "arduino_notify.py: ARDUINO_SERIAL_PORT non impostata e --port non "
            "fornito, notifica LED Arduino saltata (componente opzionale).",
            file=sys.stderr,
        )
        return 0

    try:
        import serial  # pyserial
    except ImportError:
        print(
            "arduino_notify.py: modulo pyserial non disponibile, notifica LED "
            "Arduino saltata. Installare con: "
            "python3 -m pip install --user --break-system-packages pyserial",
            file=sys.stderr,
        )
        return 0

    payload = STATUS_TO_BYTE[args.status]

    try:
        with serial.Serial(args.port, args.baud, timeout=SERIAL_TIMEOUT_SECONDS) as ser:
            ser.write(payload)
    except Exception as exc:  # qualunque errore hardware/permessi non deve bloccare il watchdog
        print(
            f"arduino_notify.py: impossibile inviare lo stato '{args.status}' "
            f"su {args.port}: {exc}",
            file=sys.stderr,
        )
        return 0

    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
