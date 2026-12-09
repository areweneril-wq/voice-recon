# voice-recon

Prywatna aplikacja do dyktowania i nagrywania notatek (np. ze spotkań), lokalnej transkrypcji mowy na tekst oraz prowadzenia katalogu spraw per osoba (imię i nazwisko).

## Cel

- Szybkie dyktowanie lub nagrywanie rozmowy na telefonie i komputerze.
- Automatyczna transkrypcja nagrania na tekst, w pełni na urządzeniu.
- Katalog osób: każda notatka trafia do teczki konkretnej osoby. Aplikacja sama proponuje dopasowanie (albo założenie nowej teczki), a użytkownik je potwierdza.
- Zgodność z RODO jako priorytet: dane nie opuszczają urządzenia.

## Założenia MVP

- Jeden użytkownik (właściciel aplikacji).
- Działanie w pełni lokalne, bez chmury i bez wysyłania nagrań na zewnątrz.
- Platformy: Android i macOS.
- Rekomendowany stos: Flutter + whisper.cpp (lokalne rozpoznawanie mowy).
- Dane szczególnych kategorii (art. 9 RODO) na razie poza zakresem.

## Dokumentacja

Dokument projektowy: https://claude.ai/artifact/RKhYmb8mBdXR23WoyHhSWF

## Status

Repozytorium założone; kod MVP jeszcze nie powstał.
