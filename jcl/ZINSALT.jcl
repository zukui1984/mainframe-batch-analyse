//ZINSALT  JOB 1,NOTIFY=&SYSUID
//*-------------------------------------------------------------
//* Schritt 1: COBOL-Programm uebersetzen und binden
//*-------------------------------------------------------------
//COBRUN   EXEC IGYWCL
//COBOL.SYSIN  DD DSN=&SYSUID..CBL(ZINSALT),DISP=SHR
//LKED.SYSLMOD DD DSN=&SYSUID..LOAD(ZINSALT),DISP=SHR
//*-------------------------------------------------------------
//* Schritt 2: Programm starten, wenn Schritt 1 geklappt hat
//* SALDEN: Konto, Art, Saldo (2 Nachkommastellen), Zinssatz
//*-------------------------------------------------------------
//         IF RC <= 4 THEN
//RUN      EXEC PGM=ZINSALT
//STEPLIB  DD DSN=&SYSUID..LOAD,DISP=SHR
//SALDEN   DD *
0001 EINKAUF  0100000 1500
0001 BARGELD  0024000 2500
0002 EINKAUF  0080000 1500
0003 EINKAUF  0120000 1500
0003 BARGELD  0048000 2500
/*
//SYSOUT   DD SYSOUT=*
//         ENDIF
