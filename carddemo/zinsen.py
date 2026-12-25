"""
Vereinfachter Nachbau der Zinsberechnung aus dem COBOL-Programm CBACT04C.

Ziel: zeigen, warum das letzte Konto im Original keine Zinsen bekommt.
Kontostände und Zinssatz stammen aus den CardDemo-Beispieldaten,
nur die verzinsten Salden (1000.00) sind erfunden. Aufruf: python zinsen.py
"""
from decimal import Decimal, ROUND_DOWN

# Jahreszins in Prozent, Quelle: discgrp.txt (Gruppe DEFAULT, Kategorie 01/0001)
ZINSSATZ = Decimal("15.00")

# Kontonummer: Kontostand vor dem Lauf, Quelle: acctdata.txt, Zeile 1 bis 3
KONTEN = {1: Decimal("194.00"), 2: Decimal("158.00"), 3: Decimal("147.00")}

# (Kontonummer, verzinster Saldo). Erfunden, weil in tcatbal.txt alle Salden 0 sind
SALDEN = [(1, Decimal("1000.00")), (2, Decimal("1000.00")), (3, Decimal("1000.00"))]


def monatszins(saldo):
    """Saldo x Jahreszins / 1200. COBOL schneidet ohne ROUNDED ab."""
    return (saldo * ZINSSATZ / 1200).quantize(Decimal("0.01"), ROUND_DOWN)


def zinslauf(korrigiert):
    konten = dict(KONTEN)
    letztes_konto = None
    summe = Decimal("0")

    for konto, saldo in SALDEN:
        if konto != letztes_konto:
            # Neues Konto: zuerst das vorherige Konto aktualisieren
            if letztes_konto is not None:
                konten[letztes_konto] += summe
            summe = Decimal("0")
            letztes_konto = konto
        summe += monatszins(saldo)

    # Dieser Schritt wird im Original nie erreicht
    if korrigiert and letztes_konto is not None:
        konten[letztes_konto] += summe

    return konten


original = zinslauf(korrigiert=False)
korrektur = zinslauf(korrigiert=True)

print("Konto   Vorher  Original  Korrigiert")
for konto in KONTEN:
    hinweis = "  <-- Zins fehlt" if original[konto] != korrektur[konto] else ""
    print(f"{konto:>5}{KONTEN[konto]:>9}{original[konto]:>10}{korrektur[konto]:>12}{hinweis}")
