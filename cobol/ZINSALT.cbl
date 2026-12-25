      *----------------------------------------------------------------
      * ZINSALT: Monatszinsen je Konto berechnen
      * Version MIT FEHLER: Die Summe fuer das letzte Konto fehlt.
      *----------------------------------------------------------------
       IDENTIFICATION DIVISION.
       PROGRAM-ID. ZINSALT.

       ENVIRONMENT DIVISION.
       CONFIGURATION SECTION.
       SPECIAL-NAMES.
           DECIMAL-POINT IS COMMA.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
      * SALDEN ist der DD-Name in der JCL
           SELECT SALDEN-DATEI ASSIGN TO SALDEN.

       DATA DIVISION.
       FILE SECTION.
       FD  SALDEN-DATEI RECORDING MODE F.
       01  SALDEN-SATZ.
           05  S-KONTO          PIC 9(4).
           05  FILLER           PIC X.
           05  S-ART            PIC X(8).
           05  FILLER           PIC X.
           05  S-SALDO          PIC 9(5)V99.
           05  FILLER           PIC X.
           05  S-ZINSSATZ       PIC 99V99.
           05  FILLER           PIC X(54).

       WORKING-STORAGE SECTION.
       01  WS-DATEI-ENDE        PIC X         VALUE 'N'.
       01  WS-ALTES-KONTO       PIC 9(4)      VALUE ZERO.
       01  WS-ZINS              PIC 9(7)V99   VALUE ZERO.
       01  WS-SUMME-KONTO       PIC 9(7)V99   VALUE ZERO.
       01  WS-BETRAG-AUS        PIC Z.ZZZ.ZZ9,99.

       PROCEDURE DIVISION.
       HAUPTPROGRAMM.
           OPEN INPUT SALDEN-DATEI
           PERFORM SATZ-LESEN
           PERFORM UNTIL WS-DATEI-ENDE = 'J'
               PERFORM SATZ-VERARBEITEN
               PERFORM SATZ-LESEN
           END-PERFORM
           CLOSE SALDEN-DATEI
           GOBACK.

       SATZ-LESEN.
           READ SALDEN-DATEI
               AT END MOVE 'J' TO WS-DATEI-ENDE
           END-READ.

       SATZ-VERARBEITEN.
      * Neue Kontonummer? Dann zuerst das alte Konto abschliessen
           IF S-KONTO NOT = WS-ALTES-KONTO
               IF WS-ALTES-KONTO NOT = ZERO
                   PERFORM KONTO-ABSCHLIESSEN
               END-IF
               MOVE S-KONTO TO WS-ALTES-KONTO
           END-IF
           COMPUTE WS-ZINS ROUNDED = S-SALDO * S-ZINSSATZ / 1200
           ADD WS-ZINS TO WS-SUMME-KONTO
           MOVE WS-ZINS TO WS-BETRAG-AUS
           DISPLAY 'KONTO ' S-KONTO '  ' S-ART WS-BETRAG-AUS.

       KONTO-ABSCHLIESSEN.
           MOVE WS-SUMME-KONTO TO WS-BETRAG-AUS
           DISPLAY '  SUMME ' WS-ALTES-KONTO '        ' WS-BETRAG-AUS
           MOVE ZERO TO WS-SUMME-KONTO.
