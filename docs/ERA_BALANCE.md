# Ekonomia pilota · R01 i pierwsza epoka R02

Przy trzech sesjach po 10 minut dziennie i 4 kliknięciach/s gracz bez reklam i wydatków osiągnął **F100 po 18,67 dnia**. Zajęło to 570 minut aktywnej gry. Pierwsze 19 Flushy zajęło w R01 120 minut, a po Prestige w R02 70 minut. W R02 działają też trwała premia z F100 i premia z pięciu GP. Sam stosunek mnożnika Prestige do kosztów wynosi 10/9,5.

## Pomiar

[Symulator](../godot/tests/era_sim.gd) uruchamia w Godot 4.7.2 faktyczne metody `tick`, `tap`, `buy`, `flush`, `prestige` i rozliczanie offline. Sesje zaczynają się co 8 godzin. Każde 10 sekund obejmuje 6 sekund klikania z podaną częstotliwością oraz 4 sekundy przerwy na zakupy. Gracz wykonuje do trzech zakupów, w tym do dwóch ulepszeń PP, a resztę przeznacza na MAX najwyższych dostępnych generatorów. Próg sprawdza co 10 sekund i przy powrocie. Prestige wykonuje od razu. Brak bonusów za wydarzenia, reklamy, osiągnięcia, GTP, wyposażenie i wydawanie GP. To symulacja jednej strategii zakupów.

| Sesje dziennie | Kliknięcia/s | Efekt testowy  | Dni do R01 F100 | Minuty aktywne do R01 F100 | Dni od startu do R02 F19 |
| -------------- | -----------: | -------------- | --------------: | -------------------------: | -----------------------: |
| 3 × 10 min     |            1 | brak           |           24,00 |                        727 |                    27,67 |
| 3 × 10 min     |            4 | brak           |       **18,67** |                    **570** |                **21,33** |
| 3 × 10 min     |           10 | brak           |           17,33 |                        520 |                    19,01 |
| 3 × 5 min      |            4 | brak           |           33,33 |                        500 |                    37,67 |
| 3 × 10 min     |            4 | klik +50%      |           18,33 |                        550 |                    20,34 |
| 3 × 10 min     |            4 | produkcja +50% |           15,67 |                      477,3 |                    17,67 |
| 3 × 10 min     |            4 | oba +50%       |           14,00 |                      420,8 |                    15,67 |

W tabeli użyto ziarna 42. Powtórzenie wariantu podstawowego z ziarnem 7 dało 18,67 dnia i 569,3 minuty aktywne do F100. Efekty +50% to modyfikatory symulowane przez cały przebieg, bez zmian ofert i cen GTP. Oba zwiększają właściwą wartość o 50% przy tym samym stanie. Udział PP/s w kliknięciu otrzymuje mnożnik tylko raz. **Siła kliknięcia ma mniejszy wpływ na czas kampanii**. Sam bonus do kliknięć oszczędza 20 minut aktywnych, a premia produkcji 92,7 minuty. Przy ustalaniu cen warto uwzględnić tę różnicę.

## Przebieg podstawowy

| Próg     | Dni od startu | Minuty aktywne od startu | Odbudowa 50% poprzedniego PP/s po Floodzie | Czas następnej próby |
| -------- | ------------: | -----------------------: | -----------------------------------------: | -------------------: |
| R01 F20  |          4,33 |                      130 |                                      270 s |                600 s |
| R01 F45  |          9,00 |                      270 |                                      600 s |                650 s |
| R01 F70  |         13,33 |                      400 |                                      530 s |                600 s |
| R01 F91  |         17,00 |                    510,3 |                 poniżej 50% do końca próby |                580 s |
| R01 F100 |         18,67 |                      570 |                                          — |                 70 s |
| R02 F19  |         21,33 |                      640 |                                          — |        koniec pilota |

Pierwsze Flushe zajęły 110, 160 i 220 sekund aktywnych. Każdy reset zeruje PP/s. Pierwszy generator został kupiony po 10 sekundach przy 4 kliknięciach/s. Najdłuższe oczekiwanie przy 1 kliknięciu/s wyniosło 30 sekund. Po F91 gracz uzyskał wymagane PP po powrocie offline, zanim odbudował połowę 80,3T PP/s sprzed resetu. W testach wewnętrznych warto osobno obserwować graczy kończących sesję zaraz po Floodzie. Bez generatora do czasu powrotu nie nalicza się dochód.

## Kalibracja

[Krzywa kosztów](../godot/data/balance/era_economy.json) wiąże cele z przychodem brutto. Pomiędzy progami wzrost jest geometryczny. Utrzymano 22 podstawowe generatory oraz 4 związane z rurami. Zmieniono ich ceny, wydajność i dostępność. Ostatni podstawowy generator kosztuje 1,6e16 PP od F92. Gracz kupił go przy **F95, po 540 minutach aktywnie**. Dawny koszt 1e24 PP przekraczał budżet finału 2e18 PP. Dla 16 z 56 ulepszeń PP dostosowano progi lub koszt. Żadne nie wymaga historycznej lokacji. Ceny 37 węzłów Royal Flush pozostają bez zmian.

| Nowy generator      | Dostępność | Cena pierwszej sztuki w PP | Bazowe PP/s | Pierwszy zakup w symulacji | Minuty aktywne od startu |
| ------------------- | ---------- | -------------------------: | ----------: | -------------------------- | -----------------------: |
| Zbieracz liści      | R01 F0     |                         45 |        0,55 | F0                         |                      0,3 |
| Budowniczy kanałów  | R01 F20    |                      6 000 |          40 | F20                        |                    137,3 |
| Czeladnik bednarza  | R01 F45    |                      5,5e8 |       2,7e5 | F45                        |                    280,3 |
| Mistrz fajansu      | R01 F70    |                       6e11 |       9,5e7 | F71                        |                      417 |
| Królewski hydraulik | R01 F91    |                       9e14 |      5,3e10 | F92                        |                    526,8 |
| Maszynista parowy   | R02 F0     |                      617,5 |           1 | F1                         |                    571,3 |

Pięć nowych generatorów kosztuje 5,6–9,3% pierwszego celu po odblokowaniu. Budowniczy kanałów kosztuje 0,43%, aby pomóc w odbudowie po pierwszym Floodzie. Nowe ceny rosną o 15% za sztukę. Dotychczasowe generatory zachowują indywidualne tempo wzrostu cen. Utrzymano premiowanie poziomów 10–5000. Próba z premią ×2 co 25 poziomów trwała 25,67 dnia do F100, poza przyjętym przedziałem 18–24 dni.

## Odtworzenie

```sh
cd godot
godot --headless --script tests/era_balance.gd
godot --headless --script tests/era_sim.gd -- free 4 600 42
godot --headless --script tests/era_sim.gd -- free 4 600 42 milestone25
```

Argumenty symulacji określają kolejno wariant (`free`, `tap`, `production`, `both`), tempo (1, 4 lub 10), czas sesji w sekundach i ziarno RNG. Dodatkowy parametr `estimate` zastępuje indywidualne kliknięcia przybliżeniem na potrzeby szybkiej kalibracji. Wszystkie wyniki tabel pochodzą z dokładnych przebiegów. Pole `recovered_s` dotyczy pierwszej próby po Floodzie. Wartość −1 oznacza brak pomiaru lub nieosiągnięcie połowy poprzedniej produkcji. Wiersz `DONE` zawiera rozdział, liczbę zakończonych Flushy i sekundę pierwszego zakupu w bieżącej próbie dla każdego nabytego generatora.

[Test ekonomii](../godot/tests/era_balance.gd) oddzielnie sprawdza wszystkie 119 przejść, sześć generatorów, zgodność zakupu ręcznego, MAX i AutoBuy, aktywację obu przedmiotów ×2, limity premii z toalet oraz saldo 1e1000 PP przy zakupie, skoku w czasie i powrocie offline.
