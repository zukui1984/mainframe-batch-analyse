# Analyse: Zinsberechnung in AWS CardDemo

Analyse eines bestehenden COBOL-Batchprogramms aus Sicht des **Application Supports**: Was macht der Job, welche Daten braucht er, was kann schiefgehen und was prüft man bei einem Fehler?

Grundlage ist [AWS CardDemo](https://github.com/aws-samples/aws-mainframe-modernization-carddemo), eine öffentliche Kreditkarten-Demoanwendung für den Mainframe (Apache License 2.0). Der Originalcode stammt nicht von mir und ist hier nur verlinkt.

| | |
|---|---|
| **Job (JCL)** | [`INTCALC`](https://github.com/aws-samples/aws-mainframe-modernization-carddemo/blob/main/app/jcl/INTCALC.jcl) |
| **Programm (COBOL)** | [`CBACT04C`](https://github.com/aws-samples/aws-mainframe-modernization-carddemo/blob/main/app/cbl/CBACT04C.cbl) |
| **Aufgabe** | Monatliche Zinsen je Konto berechnen und buchen |

## 1. Kurz erklärt

Das Programm liest die Salden aller Konten, sucht den passenden Zinssatz, berechnet die Monatszinsen, schreibt dafür eine Buchung und erhöht den Kontostand.

```mermaid
flowchart LR
    A[TCATBALF<br/>Salden je Kategorie] --> P[CBACT04C<br/>Zinsen berechnen]
    B[DISCGRP<br/>Zinssätze] --> P
    C[XREFFILE<br/>Konto und Karte] --> P
    P <--> D[ACCTFILE<br/>Kontostamm]
    P --> E[SYSTRAN<br/>neue Zinsbuchungen]
```

## 2. Dateien des Jobs

| DD-Name | Inhalt | Zugriff |
|---|---|---|
| `TCATBALF` | Saldo je Konto und Buchungskategorie (VSAM KSDS) | Lesen, der Reihe nach |
| `DISCGRP` | Zinssatz je Kontogruppe und Kategorie (VSAM KSDS) | Lesen über Schlüssel |
| `XREFFILE` / `XREFFIL1` | Zuordnung Karte und Konto, mit Alternativindex | Lesen über Kontonummer |
| `ACCTFILE` | Kontostamm (VSAM KSDS) | Lesen **und Ändern** |
| `TRANSACT` | Neue Zinsbuchungen (`SYSTRAN(+1)`, neue GDG-Generation) | Schreiben |

## 3. Ablauf im Programm

1. Alle Dateien öffnen
2. Nächsten Saldo aus `TCATBALF` lesen
3. Bei einem neuen Konto: das vorherige Konto aktualisieren, dann die neuen Kontodaten lesen
4. Zinssatz suchen. Fehlt er für die Kontogruppe, gilt die Gruppe `DEFAULT`
5. Zinsen berechnen und eine Buchung schreiben
6. Am Ende alle Dateien schließen

**Formel:** `Monatszins = Saldo × Jahreszinssatz / 1200`

Die 1200 steht für 12 Monate × 100 (Prozent). Beispiel: 1.000,00 × 15 / 1200 = **12,50**

## 4. Einordnung im Batchablauf

`CLOSEFIL` → **`INTCALC`** → `COMBTRAN` → `WAITSTEP` → `OPENFIL`

`CLOSEFIL` gibt die Dateien frei, die sonst von CICS (dem Online-System) benutzt werden. `COMBTRAN` führt die Zinsbuchungen danach mit den übrigen Buchungen zusammen. `OPENFIL` stellt die Dateien wieder für CICS bereit.

## 5. Gefundene Probleme

### 5.1 Das letzte Konto wird nicht aktualisiert

Ein Konto wird erst aktualisiert, wenn das **nächste** Konto gelesen wird. Nach dem letzten Konto kommt keines mehr. Für diesen Fall gibt es zwar einen `ELSE`-Zweig, er wird aber nie erreicht: Sobald `END-OF-FILE` auf `'Y'` steht, endet die Schleife sofort.

**Test mit drei Konten, von einer KI mit GnuCOBOL unter Linux ausgeführt, nicht auf z/OS (Saldo je 1.000,00, Zinssatz 15 %, erwarteter Zins je 12,50):**

| Konto | Vorher | Nachher (Original) | Nachher (korrigiert) |
|---|---:|---:|---:|
| 1 | 194,00 | 206,50 | 206,50 |
| 2 | 158,00 | 170,50 | 170,50 |
| 3 | 147,00 | **147,00** | **159,50** |

Die Buchung für Konto 3 wird geschrieben, der Kontostand aber nicht erhöht. Buchungen und Kontostand passen also nicht mehr zusammen, obwohl der Job normal endet.

Der gleiche Effekt lässt sich mit dem kleinen Python-Skript [`zinsen.py`](zinsen.py) nachvollziehen (`python zinsen.py`, keine Installation weiterer Pakete nötig).

**Korrekturvorschlag:** den unerreichbaren `ELSE`-Zweig entfernen und das letzte Konto nach der Schleife aktualisieren:

```cobol
           END-PERFORM.
           IF WS-FIRST-TIME = 'N'
               PERFORM 1050-UPDATE-ACCOUNT
           END-IF.
```

**Hinweis:** Dieser Fehler ist im Originalprojekt bereits als [Issue #64](https://github.com/aws-samples/aws-mainframe-modernization-carddemo/issues/64) gemeldet (Oktober 2026, Stand Dezember 2026 noch offen). Ich habe ihn hier nachvollzogen und mit einem eigenen Beispiel gezeigt.

### 5.2 Ein zweiter Lauf bucht die Zinsen doppelt

Das Programm prüft nicht, ob die Zinsen schon gebucht wurden. Im Test stieg Konto 1 beim zweiten Lauf von 206,50 auf 219,00. Das Datum steht außerdem fest in der JCL (`PARM='2022071800'`), deshalb entstehen beim zweiten Lauf dieselben Buchungsnummern.

**Für den Betrieb heißt das:** Den Job nach einem Abbruch nicht einfach neu starten. Zuerst klären, welche Konten schon geändert wurden, und bei Bedarf `ACCTFILE` aus der Sicherung zurückholen.

### 5.3 Die Kontogruppe ist in den Beispieldaten leer

In den mitgelieferten Kontodaten ist das Feld `ACCT-GROUP-ID` leer. Der Gruppenname (z. B. `A000000000`) steht stattdessen im Feld für die Postleitzahl. Dadurch gilt für alle Konten der Zinssatz `DEFAULT`.

Das kann fachlich falsch sein: In der EBCDIC-Datei hat Konto 49 den Eintrag `ZEROAPR` (0 % Zinsen), würde aber mit 15 % verzinst. Der Job meldet das nur als Hinweis (`DISCLOSURE GROUP RECORD MISSING`) und nicht als Fehler.

## 6. Verwendete Testdaten

| Wert | Quelle | Warum? |
|---|---|---|
| Konten 1 bis 3 mit 194,00 / 158,00 / 147,00 | [`acctdata.txt`](https://github.com/aws-samples/aws-mainframe-modernization-carddemo/blob/main/app/data/ASCII/acctdata.txt), Zeile 1 bis 3 | Drei Konten reichen, um das erste, ein mittleres und das letzte Konto zu vergleichen |
| Zinssatz 15,00 % | [`discgrp.txt`](https://github.com/aws-samples/aws-mainframe-modernization-carddemo/blob/main/app/data/ASCII/discgrp.txt), Gruppe `DEFAULT`, Kategorie `01`/`0001` | Diesen Satz verwendet das Programm, weil die Kontogruppe leer ist (siehe 5.3) |
| Verzinster Saldo 1.000,00 | **Erfunden** | In [`tcatbal.txt`](https://github.com/aws-samples/aws-mainframe-modernization-carddemo/blob/main/app/data/ASCII/tcatbal.txt) stehen alle Salden auf 0. Damit wäre der Zins immer 0 und der Fehler unsichtbar |

## 7. Checkliste bei Störungen

| Anzeichen | Mögliche Ursache | Erste Prüfung |
|---|---|---|
| `ERROR OPENING ...` | Datei fehlt oder ist noch durch CICS belegt | Ist `CLOSEFIL` gelaufen? File Status im `SYSOUT` ansehen |
| `ACCOUNT NOT FOUND` | Konto fehlt in `ACCTFILE` oder `XREFFILE` | Kontonummer in beiden Dateien suchen |
| `ERROR READING DEFAULT DISCLOSURE GROUP` | Auch der Standardzinssatz fehlt | Wurde `DISCGRP` richtig geladen? |
| Abbruch mit `U0999` | Das Programm hat sich nach einem Dateifehler selbst beendet | Meldung direkt vor `ABENDING PROGRAM` lesen |
| Job endet normal, aber Beträge stimmen nicht | Siehe Abschnitt 5 | Summe der Zinsbuchungen mit der Änderung der Kontostände vergleichen |

---

Zurück zum [Praxisprojekt](../README.md)
