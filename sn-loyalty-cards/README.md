# SN Loyalty Cards — Garmin Connect IQ App

[![SN Loyalty Cards](./assets/sn-loyalty-cards-hero-1440x720.png)](https://apps.garmin.com/apps/01540705-9861-4ab2-88c9-fab9ee4e434c)

**[Pobierz w Garmin Connect IQ Store](https://apps.garmin.com/apps/01540705-9861-4ab2-88c9-fab9ee4e434c)**

Minimalistyczna, w 100% offline aplikacja na zegarki Garmin AMOLED (z **Forerunner 970 (`fr970`)** na czele) do szybkiego wyświetlania kodów kreskowych i QR kart lojalnościowych przy kasie.

## Funkcje
- **100% offline, bez kont i zewnętrznych stron** — wszystkie kody generowane są lokalnie na zegarku w Monkey C (zero połączeń sieciowych, brak zawieszania się przy starcie).
- **Konfiguracja wyłącznie w Ustawieniach Connect IQ** — do 5 slotów kart (etykieta, kod, format); puste sloty są automatycznie ukrywane.
- **Obsługiwane formaty:**
  - **Auto** — automatycznie rozpoznaje poprawny EAN-13, krótkie kody Code 128 lub QR Code
  - **EAN-13** — 12 lub 13 cyfr (np. Moja Biedronka)
  - **Code 128** — kompaktowy tryb C dla numerów oraz tryb B dla znaków ASCII
  - **QR Code** — wersje 1–4, ECC L, do 78 bajtów (np. Lidl Plus, karty klubowe)
- **Proste sterowanie:** przyciski **UP / DOWN** (lub swipe / **START**) przełączają zapisane karty w pętli; aplikacja zapamiętuje ostatnio wybraną kartę.
- **Glance View** — szybki podgląd na liście widżetów z liczbą zapisanych kart i natywnym czerwonym motywem **SN** (`GLANCE_THEME_RED`).
- **Języki:** polski (`pol`) i angielski (`eng`).

## Generowanie grafik pod Connect IQ Store
```bash
python3 scripts/generate_assets.py
```

## Budowanie
```bash
./build.sh
```
Buduje:
- `bin/sn-loyalty-cards.prg` — symulator / sideloading (`fr970`)
- `bin/sn-loyalty-cards.iq` — produkcyjna paczka Connect IQ Store (`manifest.xml`)
- `bin/sn-loyalty-cards-beta.iq` — paczka Beta (`manifest-beta.xml`)

## Testy jednostkowe (Run No Evil)
Wymagają uruchomionego symulatora Connect IQ:
```bash
"$CONNECTIQ_SDK_BIN/monkeyc" -d fr970 -t -f monkey-test.jungle -o bin/sn-loyalty-cards-test.prg -y "$CONNECTIQ_DEV_KEY" -w
"$CONNECTIQ_SDK_BIN/monkeydo" bin/sn-loyalty-cards-test.prg fr970 -t
```
