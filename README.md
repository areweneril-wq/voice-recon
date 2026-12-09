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

Pierwsza wersja MVP na macOS (Flutter). Android ma już przygotowaną konfigurację, ale nie był jeszcze testowany.

## Co działa w MVP

- **Dyktowanie**: nagranie z mikrofonu (WAV 16 kHz mono), kolejne nagrania dopisują się do tekstu, tekst można też wpisać lub poprawić ręcznie.
- **Transkrypcja lokalna**: whisper.cpp (pakiet `whisper_ggml`), język polski. Model (base / small / medium) pobiera się raz w Ustawieniach; imiona i nazwiska z katalogu trafiają do podpowiedzi modelu, co poprawia ich pisownię.
- **Katalog osób**: teczki z imieniem, nazwiskiem i opcjonalnymi innymi formami (np. „Kasia”).
- **Propozycja przypisania**: po notatce aplikacja wskazuje pasujące osoby z pewnością i fragmentem tekstu, na którym się opiera, albo proponuje nową teczkę z imieniem i nazwiskiem sprowadzonym do mianownika („z Janem Kowalskim” → „Jan Kowalski”). Nic nie zapisuje się bez potwierdzenia; można też zostawić notatkę „Do przypisania”.
- **RODO**: baza w całości szyfrowana (SQLite3MultipleCiphers), klucz w Pęku kluczy macOS; nagrania kasowane po transkrypcji; usunięcie osoby kasuje wszystkie jej notatki, z `secure_delete` i `VACUUM`.

## Uruchomienie na Macu

Wymagania: Flutter 3.50+ (stable), Xcode, CocoaPods lub Swift Package Manager.

```bash
flutter pub get
flutter run -d macos
```

Przy pierwszym uruchomieniu: Ustawienia → pobierz model **Small** (~490 MB, zalecany dla polskiego). Potem aplikacja działa bez internetu. macOS zapyta o dostęp do mikrofonu.

Testy: `flutter test`.

## Struktura

- `lib/domain/matching/` – dopasowanie notatki do osoby: tokenizacja, regułowa obsługa polskiej odmiany imion i nazwisk, porównanie rozmyte (Jaro-Winkler).
- `lib/data/` – szyfrowana baza SQLite i klucz w Pęku kluczy.
- `lib/services/` – nagrywanie i transkrypcja.
- `lib/ui/` – ekrany: teczki, nowa notatka, przypisanie, teczka osoby, notatka, ustawienia.
