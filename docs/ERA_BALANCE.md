# Ekonomia kampanii · R01 i pierwsze cztery epoki R02

Przy trzech sesjach po 10 minut dziennie i 4 kliknięciach/s gracz bez reklam i zakupów za GTP osiągnął **R01 F100 po 18,67 dnia** oraz **R02 F90 po 31 dniach**. Rozszerzenie od poprzedniego limitu R02 F19 zajęło 4 godz. 55 min 40 s aktywnej gry. To wynik symulacji jednej strategii zakupów.

## Kalibracja R02

[Krzywa kosztów](../godot/data/balance/era_economy.json) wiąże cele z przychodem brutto. Pomiędzy progami wzrost jest geometryczny. Ceny i cele PP w R02 mają mnożnik ×9,5. Prestige daje ×10, trwała premia z F100 daje ×1,5, a pięć GP daje ×1,1. Po każdym Floodzie produkcja otrzymuje kolejny mnożnik ×1,5 do końca rozdziału. Premie z płytek i turbiny uwzględniają najwyżej 15 toalet bieżącego rozdziału.

Wariant odniesienia otwiera tę samą trasę do F90 ze wszystkimi pokojami, nagrodami i Floodami. Używa katalogu sprzed rozszerzenia (`d37b86c`), z Maszynistą parowym jako jedynym generatorem epokowym R02. Wyniki do R02 F20 włącznie są identyczne we wszystkich trzech próbach.

| Wariant przy 4 kliknięciach/s | Dni do R02 F90 | Minuty aktywne do R02 F90 | Minuty aktywne od R02 F19 |
| ----------------------------- | -------------: | ------------------------: | ------------------------: |
| Bez trzech nowych generatorów |          31,34 |                       946 |                       306 |
| Pierwsza wycena               |          31,01 |                     937,8 |                     297,8 |
| Wersja po korekcie            |          31,00 |                     935,7 |                     295,7 |

Pierwszy wariant technika kosztował 3,42e12 PP i dawał bazowo 4,6e7 PP/s. Gracz kupił go po 570 s w próbie trwającej 600 s. Przyrost PP/s z chwili zakupu pokrywał koszt po 43,9 s, a do końca aktywnej gry w tej próbie zostało 30 s. Po korekcie cena wynosi 2,09e12 PP, a wydajność 4,3e7 PP/s. Przy tych parametrach gracz kupił technika 40 s wcześniej, a zwrot nastąpił przed kolejnym Flushem. Tabela pokazuje czas zwrotu przy stałej produkcji bez dochodu z kliknięć i offline.

| Generator           | Udział ceny w pierwszym celu | Zakup | Sekunda próby | Wzrost PP/s po zakupie |  Zwrot | Do końca próby aktywnie |
| ------------------- | ---------------------------: | ----: | ------------: | ---------------------: | -----: | ----------------------: |
| Pompa tłokowa       |                        3,41% |   F20 |          90 s |                 9771,3 | 46,7 s |                   100 s |
| Ekipa remontowa     |                        4,85% |   F45 |         350 s |                 1,27e8 | 23,9 s |                    50 s |
| Technik ciśnieniowy |                        3,17% |   F70 |         530 s |                1,13e11 | 18,5 s |                    50 s |

Wszystkie trzy generatory kupiono w każdym z ośmiu przebiegów po korekcie. Przy sesjach pięciominutowych pierwszy zakup pompy nastąpił dopiero przy F22, a ekipy przy F46. Gracz może też ukończyć próbę po odebraniu PP offline.

## Pomiar

[Symulator](../godot/tests/era_sim.gd) uruchamia w Godot 4.7.2 faktyczne metody `tick`, `tap`, `buy`, `flush`, `prestige` i rozliczanie offline. Sesje zaczynają się co 8 godzin. Każde 10 sekund obejmuje 6 sekund klikania z podaną częstotliwością oraz 4 sekundy przerwy na zakupy. Gracz wykonuje do trzech zakupów, w tym do dwóch ulepszeń PP, a resztę przeznacza na MAX najwyższych dostępnych generatorów. Próg sprawdza co 10 sekund i przy powrocie. Prestige wykonuje od razu. Brak bonusów za wydarzenia, reklamy, osiągnięcia, GTP, wyposażenie i wydawanie GP.

| Sesje dziennie | Kliknięcia/s | Efekt testowy  | Dni do R01 F100 | Minuty do R01 F100 | Dni do R02 F19 | Dni do R02 F90 | Minuty do R02 F90 |
| -------------- | -----------: | -------------- | --------------: | -----------------: | -------------: | -------------: | ----------------: |
| 3 × 10 min     |            1 | brak           |           24,00 |                727 |          27,67 |          38,34 |              1156 |
| 3 × 10 min     |            4 | brak           |           18,67 |                570 |          21,33 |          31,00 |             935,7 |
| 3 × 10 min     |           10 | brak           |           17,33 |                520 |          19,01 |          27,67 |               830 |
| 3 × 5 min      |            4 | brak           |           33,33 |                500 |          37,67 |          56,00 |               840 |
| 3 × 10 min     |            4 | klik +50%      |           18,33 |                550 |          20,34 |          29,34 |             885,2 |
| 3 × 10 min     |            4 | produkcja +50% |           15,67 |              477,3 |          17,67 |          25,01 |             758,5 |
| 3 × 10 min     |            4 | oba +50%       |           14,00 |              420,8 |          15,67 |          23,01 |               698 |

Minuty obejmują aktywną grę od startu, dni także przerwy między sesjami. W tabeli użyto ziarna 42. Powtórzenie wariantu podstawowego z ziarnem 7 dało 30,67 dnia i 925,7 min do R02 F90. Dodatkowe 50% działa przez cały przebieg na wskazanym kanale. Udział PP/s w kliknięciu otrzymuje mnożnik tylko raz. W porównaniu z wariantem bez premii kliknięcia skróciły czas aktywny o 50,5 min, a produkcja o 177,2 min. Ceny GTP i przedmioty pozostały bez zmian.

## Przebieg podstawowy

| Próg     | Dni od startu | Minuty aktywne od startu | Odbudowa 50% poprzedniego PP/s po Floodzie | Czas następnej próby |
| -------- | ------------: | -----------------------: | -----------------------------------------: | -------------------: |
| R01 F20  |          4,33 |                      130 |                                      270 s |                600 s |
| R01 F45  |          9,00 |                      270 |                                      600 s |                650 s |
| R01 F70  |         13,33 |                      400 |                                      530 s |                600 s |
| R01 F91  |         17,00 |                    510,3 |                 poniżej 50% do końca próby |                580 s |
| R01 F100 |         18,67 |                      570 |                                          — |                 70 s |
| R02 F19  |         21,33 |                      640 |                                          — |                550 s |
| R02 F20  |         21,34 |                    649,2 |                                       70 s |                190 s |
| R02 F45  |         24,34 |                      739 |                                      350 s |                400 s |
| R02 F70  |         28,33 |                      850 |                                      520 s |                580 s |
| R02 F88  |         30,67 |                    925,2 |                                          — |                290 s |
| R02 F90  |         31,00 |                    935,7 |                                          — |                limit |

Pierwsze Flushe zajęły 110, 160 i 220 sekund aktywnych. Każdy reset zeruje PP/s i stan generatorów. Flood dodatkowo zeruje ulepszenia PP. Pierwszy generator po resecie kupowano w ciągu 10 s przy 4 kliknięciach/s, a w ciągu 30 s przy 1 kliknięciu/s. Po R01 F91 gracz osiągnął próg dzięki przychodom offline, zanim odbudował połowę 80,3T PP/s sprzed resetu. W testach wewnętrznych warto obserwować graczy kończących sesję zaraz po Floodzie. Bez generatora do czasu powrotu nie nalicza się dochód.

W nowej kampanii R02 F25 zwiększa efektywność offline z 50% do 60%. R02 F50 odblokowuje dodatkowe miejsce i daje 100 GTP poza limitem dziennym. R02 F75 odblokowuje efekt kliknięcia. Każdy Flush wciąż daje dokładnie 1 FP. Nagrody zależą od łącznej liczby Flushy, więc w zaimportowanych zapisach ich terminy mogą się różnić.

## Dostępność generatorów i ulepszeń

Katalog zawiera 22 podstawowe generatory, 4 generatory z gałęzi rur i 9 generatorów epokowych. Ostatni podstawowy generator kosztuje 1,6e16 PP od F92. Gracz kupił go w R01 przy **F95, po 540 minutach aktywnie**. W R01 dostępnych jest 56 ulepszeń PP. W R02 można kupić 54 z nich po spełnieniu wymagań. Próbę zakupu pierwszego poziomu każdego ulepszenia przeprowadzono w osobnym teście przy F90 z przyznanym saldem PP. Progi F92 i F95 leżą poza tym zakresem. Ceny 37 węzłów Royal Flush pozostają bez zmian.

| Generator epokowy   | Dostępność | Cena pierwszej sztuki w PP | Bazowe PP/s | Pierwszy zakup | Minuty aktywne od startu |
| ------------------- | ---------- | -------------------------: | ----------: | -------------- | -----------------------: |
| Zbieracz liści      | R01 F0     |                         45 |        0,55 | F0             |                      0,3 |
| Budowniczy kanałów  | R01 F20    |                      6 000 |          40 | F20            |                    137,3 |
| Czeladnik bednarza  | R01 F45    |                      5,5e8 |       2,7e5 | F45            |                    280,3 |
| Mistrz fajansu      | R01 F70    |                       6e11 |       9,5e7 | F71            |                      417 |
| Królewski hydraulik | R01 F91    |                       9e14 |      5,3e10 | F92            |                    526,8 |
| Maszynista parowy   | R02 F0     |                      617,5 |           1 | F1             |                    571,3 |
| Pompa tłokowa       | R02 F20    |                    456 000 |         235 | F20            |                    650,7 |
| Ekipa remontowa     | R02 F45    |                     3,04e9 |     185 000 | F45            |                    744,8 |
| Technik ciśnieniowy | R02 F70    |                    2,09e12 |       4,3e7 | F70            |                    858,8 |

Ceny generatorów epokowych rosną o 15% za sztukę. Dotychczasowe generatory zachowują indywidualne tempo wzrostu cen. Utrzymano premiowanie poziomów 10–5000. Wcześniejsza próba z premią ×2 co 25 poziomów trwała 25,67 dnia do R01 F100, poza przyjętym przedziałem 18–24 dni.

## Odtworzenie

```sh
cd godot
godot --headless --script tests/era_balance.gd
godot --headless --script tests/era_sim.gd -- free 4 600 42 baseline
godot --headless --script tests/era_sim.gd -- free 4 600 42
godot --headless --script tests/era_sim.gd -- free 4 600 42 milestone25
```

Argumenty symulacji określają kolejno wariant (`free`, `tap`, `production`, `both`), tempo (1, 4 lub 10), czas sesji w sekundach i ziarno RNG. Opcja `baseline` pomija trzy generatory dodane w R02 F20–90. Parametr `estimate` zastępuje indywidualne kliknięcia przybliżeniem na potrzeby szybkiej kalibracji. Wszystkie wyniki tabel pochodzą z dokładnych przebiegów. Pole `recovered_s` dotyczy pierwszej próby po Floodzie. Wartość −1 oznacza brak pomiaru lub nieosiągnięcie połowy poprzedniej produkcji. Wiersz `PURCHASES` podaje szczegóły pierwszego zakupu każdego generatora epokowego, w tym koszt, przyrost PP/s oraz ich iloraz w sekundach. Wiersz `DONE` zawiera rozdział, liczbę zakończonych Flushy i sekundę pierwszego zakupu w bieżącej próbie dla każdego nabytego generatora.

[Test ekonomii](../godot/tests/era_balance.gd) sprawdza 190 przejść, dziewięć generatorów epokowych, zakupy ręczne, MAX i kolejkę AutoBuy, ulepszenia PP, nagrody jednorazowe, aktywację obu przedmiotów ×2, limity premii z toalet oraz saldo 1e1000 PP przy zakupie, skoku w czasie i powrocie offline.
