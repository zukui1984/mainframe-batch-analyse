# Mainframe-Praxisprojekt: Zinsberechnung mit COBOL und JCL

<img src="bilder/zinsneu-test.gif" width="800" alt="Test ohne Korrektur: Job endet mit CC 0004">

Ein kleines Übungsprojekt aus Sicht des **Application Supports**: Ein COBOL-Batchjob läuft fehlerfrei durch, liefert aber ein falsches Ergebnis. Ich zeige den Fehler, die Ursache, die Korrektur und eine Kontrolle, die solche Fehler künftig meldet.

**Technik:** 
- COBOL
- JCL
- z/OS (IBM Z Xplore)
- VS Code mit Zowe Explorer

## Worum geht es?

Das Programm liest Salden, berechnet daraus die Monatszinsen und bildet eine Summe je Konto (**Gruppenwechsel**).

`Monatszins = Saldo × Jahreszinssatz / 1200` (12 Monate × 100 Prozent)

```mermaid
flowchart LR
    A[SALDEN<br/>Eingabedaten in der JCL] --> B[COBOL-Programm<br/>Zinsen berechnen]
    B --> C[SYSOUT<br/>Zinsen und Kontosummen]
    B --> D[Return Code<br/>0 = OK, 4 = prüfen]
```

## Dateien

| Datei | Inhalt |
|---|---|
| [`cobol/ZINSALT.cbl`](https://github.com/zukui1984/mainframe-batch-analyse/blob/master/cobol/ZINSALT.cbl) | Programm **mit** Fehler |
| [`cobol/ZINSNEU.cbl`](https://github.com/zukui1984/mainframe-batch-analyse/blob/master/cobol/ZINSNEU.cbl) | Korrigiertes Programm mit Kontrollsumme |
| [`jcl/ZINSALT.jcl`](https://github.com/zukui1984/mainframe-batch-analyse/blob/master/jcl/ZINSALT.jcl), [`jcl/ZINSNEU.jcl`](https://github.com/zukui1984/mainframe-batch-analyse/blob/master/jcl/ZINSNEU.jcl) | Jobs zum Übersetzen und Starten, mit Testdaten |
| [`carddemo/ANALYSE.md`](https://github.com/zukui1984/mainframe-batch-analyse/blob/master/carddemo/ANALYSE.md) | Derselbe Fehlertyp in einer größeren Anwendung (AWS CardDemo) |

## Der Fehler

Ein Konto wird erst abgeschlossen, wenn das **nächste** Konto gelesen wird. Nach dem letzten Konto kommt keines mehr, deshalb fehlt seine Summe. Der Job endet trotzdem mit `CC 0000`.

**Ausgabe von `ZINSALT`:**

```text
KONTO 0001  EINKAUF        12,50
KONTO 0001  BARGELD         5,00
  SUMME 0001               17,50
KONTO 0002  EINKAUF        10,00
  SUMME 0002               10,00
KONTO 0003  EINKAUF        15,00
KONTO 0003  BARGELD        10,00
                                   <-- Summe für Konto 0003 fehlt
```

## Die Korrektur

Nach der Schleife wird auch das letzte Konto abgeschlossen:

```cobol
           IF WS-ALTES-KONTO NOT = ZERO
               PERFORM KONTO-ABSCHLIESSEN
           END-IF
```

Zusätzlich vergleicht `ZINSNEU` am Ende zwei Summen. Sind sie ungleich, endet der Job mit `CC 0004`. So fällt der Fehler auf, auch wenn niemand die Liste liest.

**Ende der Ausgabe von `ZINSNEU`:**

```text
  SUMME 0003               25,00
ALLE EINZELZINSEN          52,50
ALLE KONTOSUMMEN           52,50
KONTROLLE OK
```

## Tests 

| Test | Erwartet |
|---|---|
| `ZINSALT` starten | `CC 0000`, aber Summe für Konto 0003 fehlt |
| `ZINSNEU` starten | `CC 0000`, `KONTROLLE OK` |
| `ZINSNEU` ohne die Korrektur starten | `CC 0004`, `KONTROLLE FEHLER` (52,50 gegen 27,50) |

Ausgeführt auf z/OS (IBM Z Xplore):

**ZINSALT Ergebnis**

<img src="bilder/2.%20zinsalt.png" width="600" alt="Ergebnis von ZINSALT">

**ZINSNEU Ergebnis**

<img src="bilder/3.%20zinsneu.png" width="600" alt="Ergebnis von ZINSNEU">

**ZINSNEU ohne die Korrektur (Test der Kontrolle)**

Die drei Korrekturzeilen sind auskommentiert. Der Job endet mit `CC 0004`, weil die Summen nicht übereinstimmen (52,50 gegen 27,50).

<img src="bilder/zinsneu-test.gif" width="800" alt="Test ohne Korrektur: Job endet mit CC 0004">

## Selbst ausführen <img src="https://github.com/zukui1984/mainframe-batch-analyse/blob/master/bilder/zinsneu-test.gif" width="800" alt="Test ohne Korrektur: Job endet mit CC 0004">

Voraussetzungen: Zugang zu z/OS (kostenlos über [IBM Z Xplore](https://www.ibm.com/products/z/resources/zxplore)), eingerichtete Zowe CLI und die Bibliotheken `<USER>.CBL`, `<USER>.JCL` und `<USER>.LOAD`.

```text
zowe files upload dir-to-pds "cobol" "<USER>.CBL"
zowe files upload dir-to-pds "jcl" "<USER>.JCL"
zowe jobs submit data-set "<USER>.JCL(ZINSALT)" --view-all-spool-content
zowe jobs submit data-set "<USER>.JCL(ZINSNEU)" --view-all-spool-content
```

## Bezug zur Praxis

Denselben Fehlertyp gibt es im Programm `CBACT04C` der öffentlichen Demoanwendung AWS CardDemo. Er ist dort als [Issue #64](https://github.com/aws-samples/aws-mainframe-modernization-carddemo/issues/64) gemeldet. Meine Analyse mit Datenfluss, Risiken beim Neustart und Checkliste für Störungen steht in [`carddemo/ANALYSE.md`](https://github.com/zukui1984/mainframe-batch-analyse/blob/master/carddemo/ANALYSE.md).

## Einsatz von KI

Code und Texte sind mit Unterstützung von KI (Claude) entstanden. Die Jobs habe ich selbst auf z/OS ausgeführt und die Ergebnisse geprüft. Alle Testdaten sind erfunden. Der Fehler ist absichtlich eingebaut, nach dem Vorbild von CBACT04C aus AWS CardDemo.

## Über mich

Nicky Kosasih, fast sechs Jahre Erfahrung im Application Support.
Mainframe-Grundlagen: [IBM Z Xplore – Advanced](https://www.credly.com/badges/265540a1-254e-425b-9454-293cb0928260)

