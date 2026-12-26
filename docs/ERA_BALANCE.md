# Ekonomia kampanii · R01–R03

Przy trzech sesjach po 10 min dziennie i 4 kliknięciach/s gracz bez reklam i zakupów za GTP dotarł do **R02 F90 po 31,00 dniach**, do **R02 F100 po 33,00 dniach** i do **R03 F100 po 45,34 dniach**. Od poprzedniego limitu R02 F90 do drugiego Prestige minęło 56 min 10 s aktywnej gry. Sam R03 zajął 6 godz. 14 min 10 s. Łącznie nowa zawartość zajęła 7 godz. 10 min 20 s aktywnej gry.

## Pomiar

[Symulator](../godot/tests/era_sim.gd) korzysta z mechaniki gry w Godot 4.7.2. Uruchamia `tick`, `tap`, `buy`, `flush`, `prestige` i rozlicza postęp offline. Sesje zaczynają się co 8 godzin. Każde 10 sekund obejmuje 6 sekund klikania z podaną częstotliwością oraz 4 sekundy przerwy na zakupy. Gracz wykonuje do trzech zakupów, w tym do dwóch ulepszeń PP, a resztę przeznacza na MAX najwyższych dostępnych generatorów. Próg sprawdza co 10 sekund i przy powrocie. Prestige wykonuje od razu. Pomija wydarzenia, reklamy, osiągnięcia, wyposażenie oraz wydawanie GP i GTP.

W tabeli dni obejmują przerwy między sesjami, a minuty tylko aktywną grę. Czasy w tabeli liczę od nowego konta z ziarnem 42. To porównanie jednej strategii zakupów. W każdym z ośmiu przebiegów wszystkie 190 przejść do R02 F90 dało identyczne czasy, cele i raportowane PP/s jak w symulacji sprzed rozszerzenia.

| Sesje dziennie | Kliknięcia/s | Premia testowa | Dni do R01 F100 | Dni do R02 F90 | Dni do R02 F100 | Dni do R03 F100 | Minuty do R03 F100 |
| -------------- | -----------: | -------------- | --------------: | -------------: | --------------: | --------------: | -----------------: |
| 3 × 10 min     |            1 | brak           |           24,00 |          38,34 |           40,34 |           54,34 |             1638,7 |
| 3 × 10 min     |            4 | brak           |           18,67 |          31,00 |           33,00 |           45,34 |               1366 |
| 3 × 10 min     |           10 | brak           |           17,33 |          27,67 |           29,33 |           40,00 |             1201,8 |
| 3 × 5 min      |            4 | brak           |           33,33 |          56,00 |           59,33 |           81,33 |               1220 |
| 3 × 10 min     |            4 | klik +50%      |           18,33 |          29,34 |           31,00 |           42,34 |             1273,8 |
| 3 × 10 min     |            4 | produkcja +50% |           15,67 |          25,01 |           26,34 |           36,34 |             1096,2 |
| 3 × 10 min     |            4 | oba +50%       |           14,00 |          23,01 |           24,34 |           33,67 |               1019 |

Powtórzenie wariantu podstawowego z ziarnem 7 dało 45 dni i 1356 min do R03 F100. Premia +50% działała przez cały przebieg na wskazanym źródle PP. Względem wariantu bez premii kliknięcia skróciły czas aktywny o 92,2 min, a produkcja o 269,8 min. Udział PP/s w kliknięciu otrzymuje mnożnik tylko raz. Ceny GTP i przedmioty pozostały bez zmian.

## Kalibracja nowych generatorów

Wariant odniesienia otwiera tę samą trasę do R03 F100 ze wszystkimi toaletami, nagrodami i Floodami. Używa generatorów sprzed rozszerzenia (`4234d9d`). Pierwsza wycena wprowadza sześć kolejnych generatorów. Ich bazowe PP/s w kolejności z tabeli wynosiły `2e10`, `1.2`, `220`, `170000`, `5e7` i `2.2e10`. Po próbie obniżyłem ceny pięciu z nich i dostosowałem ich bazową wydajność. Pozostawiłem parametry mechanika orbitalnego. We wszystkich trzech próbach czas, cel PP i produkcja dla każdego przejścia do R02 F91 włącznie były identyczne.

| Wariant przy 4 kliknięciach/s  | Dni do R02 F100 | Dni do R03 F100 | Minuty aktywne do R03 F100 | Minuty aktywne od R02 F90 |
| ------------------------------ | --------------: | --------------: | -------------------------: | ------------------------: |
| Bez sześciu nowych generatorów |           33,00 |           46,33 |                     1391,2 |                     455,5 |
| Pierwsza wycena                |           33,00 |           45,33 |                       1360 |                     424,3 |
| Wersja po korekcie             |           33,00 |           45,34 |                       1366 |                     430,3 |

Przy tej strategii nowy zestaw skrócił dojście od R02 F90 do R03 F100 o 25 min 10 s aktywnej gry w porównaniu z wariantem odniesienia. Czas zwrotu oznacza koszt pierwszego zakupu podzielony przez przyrost PP/s z chwili zakupu. Pomija klikanie, zmiany mnożników i przychód offline. Ostatnia kolumna uwzględnia wyłącznie aktywne sekundy od zakupu do następnego Flusha.

| Generator          | Pierwsza cena za szt. w PP | Cena za szt. po korekcie w PP | Zwrot przed | Zwrot po | Do Flusha po zakupie |
| ------------------ | -------------------------: | ----------------------------: | ----------: | -------: | -------------------: |
| Inżynier rakietowy |                    3,23e15 |                      2,375e15 |      14,5 s |   11,2 s |                 50 s |
| Mechanik orbitalny |                   4 963,75 |                      4 963,75 |        23 s |     23 s |                 30 s |
| Księżycowy górnik  |                  3 519 750 |                     2 436 750 |      32,6 s |   30,8 s |                120 s |
| Marsjański agronom |                   2,166e10 |                    1,71475e10 |        17 s |   13,4 s |                 50 s |
| Pompa kriogeniczna |                   2,166e13 |                    1,71475e13 |      12,4 s |   26,2 s |                 40 s |
| Sonda Kuipera      |                   2,527e16 |                     1,9855e16 |      16,4 s |    6,7 s |                 50 s |

W głównym przebiegu czas zwrotu każdej pierwszej transakcji przy stałym PP/s był krótszy niż czas pozostały do kolejnego Flusha. Przy F70 w R03 gracz odzyskał połowę produkcji w 320 s zamiast 360 s. Po korekcie MAX kupił dwie pompy za łącznie 3,6867125e13 PP. Czas zwrotu w tabeli dotyczy obu sztuk. Wybrałem niższe ceny pięciu generatorów i szybszą odbudowę produkcji po F70, choć pełna trasa zajęła o 6 min aktywnej gry więcej niż w pierwszej wycenie.

Każdy z ośmiu przebiegów po korekcie obejmował wszystkie sześć zakupów. Zakup może nastąpić później niż odblokowanie. Przy sesjach pięciominutowych pierwszy zakup górnika nastąpił przy R03 F21. Przy obu premiach +50% gracz kupił sondę przy F92.

## Postęp i odbudowa produkcji

[Krzywa kosztów](../godot/data/balance/era_economy.json) wiąże cele z przychodem brutto. Pomiędzy progami wzrost jest geometryczny. Każdy Prestige mnoży ceny i cele PP przez 9,5, a przychód przez 10. W R03 oznacza to ×90,25 dla kosztów i ×100 dla przychodu. Dodatkowo trwała premia za pierwsze F100 daje ×1,5, a łącznie 10 GP daje ×1,2. Każdy Flush przyznaje 1 FP i zeruje stan generatorów. Flood dodatkowo zeruje ulepszenia PP i daje ×1,5 do końca rozdziału. Premie z płytek i turbiny uwzględniają najwyżej 15 toalet bieżącego rozdziału.

| Próg     | Dni od startu | Minuty aktywne od startu | Powrót do 50% PP/s po Floodzie | Czas następnej próby |
| -------- | ------------: | -----------------------: | -----------------------------: | -------------------: |
| R01 F20  |          4,33 |                      130 |                          270 s |                600 s |
| R01 F45  |          9,00 |                      270 |                          600 s |                650 s |
| R01 F70  |         13,33 |                      400 |                          530 s |                600 s |
| R01 F91  |         17,00 |                    510,3 |     poniżej 50% do końca próby |                580 s |
| R01 F100 |         18,67 |                      570 |                              — |                 70 s |
| R02 F19  |         21,33 |                      640 |                              — |                550 s |
| R02 F20  |         21,34 |                    649,2 |                           70 s |                190 s |
| R02 F45  |         24,34 |                      739 |                          350 s |                400 s |
| R02 F70  |         28,33 |                      850 |                          520 s |                580 s |
| R02 F90  |         31,00 |                    935,7 |                              — |                260 s |
| R02 F91  |         31,33 |                      940 |                          500 s |                590 s |
| R02 F100 |         33,00 |                    991,8 |                              — |                 60 s |
| R03 F20  |         35,33 |                     1060 |                          130 s |                430 s |
| R03 F45  |         38,00 |                   1144,2 |                          350 s |                380 s |
| R03 F70  |         41,34 |                   1244,8 |                          320 s |                360 s |
| R03 F91  |         44,00 |                     1320 |                          370 s |                520 s |
| R03 F100 |         45,34 |                     1366 |                              — |                limit |

Po resecie gracz kupował pierwszy generator w ciągu 10 s przy 4 kliknięciach/s, a w ciągu 30 s przy 1 kliknięciu/s. Kończąc sesję tuż po Floodzie bez zakupu generatora gracz nie gromadzi przychodu offline. Po R01 F91 symulowany gracz kupił generatory i osiągnął próg dzięki przychodom offline, zanim odbudował połowę 80,3T PP/s sprzed resetu.

Na nowym koncie R02 F25 zwiększa efektywność offline z 50% do 60%. R02 F50 odblokowuje dodatkowe miejsce na kontrakt i daje 100 GTP poza limitem dziennym. R02 F75 odblokowuje efekt kliknięcia. R02 F100 daje skórkę i 150 GTP, a R03 F50 ramkę i 250 GTP. Każdy z sześciu progów od R02 F25 do R03 F50, w tym R03 F25, zwiększa też liczbę tytułów. Te nagrody zależą od łącznej liczby Flushy, więc w zaimportowanych zapisach ich terminy mogą się różnić.

## Dostępność generatorów i ulepszeń

Katalog zawiera 22 podstawowe generatory, 4 generatory z gałęzi rur i 15 generatorów epokowych. W każdym rozdziale odblokowuje się 5 właściwych mu generatorów epokowych. Ostatni podstawowy generator dostępny jest od F92. Gracz kupił go w R01 przy F95, po 540 min aktywnej gry. W każdym rozdziale osobno przetestowałem zakup pierwszego poziomu wszystkich 56 ulepszeń PP przy F100 z przyznanym saldem PP. Ostatnie dwa progi wynoszą F92 i F95. Ceny 37 węzłów Royal Flush pozostają bez zmian.

| Generator epokowy   | Dostępność | Cena pierwszej sztuki w PP | Bazowe PP/s | Pierwszy zakup | Minuty aktywne od startu |
| ------------------- | ---------- | -------------------------: | ----------: | -------------- | -----------------------: |
| Zbieracz liści      | R01 F0     |                         45 |        0,55 | F0             |                      0,3 |
| Budowniczy kanałów  | R01 F20    |                      6 000 |          40 | F20            |                    137,3 |
| Czeladnik bednarza  | R01 F45    |                      5,5e8 |     270 000 | F45            |                    280,3 |
| Mistrz fajansu      | R01 F70    |                       6e11 |       9,5e7 | F71            |                      417 |
| Królewski hydraulik | R01 F91    |                       9e14 |      5,3e10 | F92            |                    526,8 |
| Maszynista parowy   | R02 F0     |                      617,5 |           1 | F1             |                    571,3 |
| Pompa tłokowa       | R02 F20    |                    456 000 |         235 | F20            |                    650,7 |
| Ekipa remontowa     | R02 F45    |                     3,04e9 |     185 000 | F45            |                    744,8 |
| Technik ciśnieniowy | R02 F70    |                    2,09e12 |       4,3e7 | F70            |                    858,8 |
| Inżynier rakietowy  | R02 F91    |                   2,375e15 |     1,95e10 | F91            |                      949 |
| Mechanik orbitalny  | R03 F0     |                   4 963,75 |         1,2 | F0             |                    992,3 |
| Księżycowy górnik   | R03 F20    |                  2 436 750 |         190 | F20            |                   1065,2 |
| Marsjański agronom  | R03 F45    |                 1,71475e10 |     160 000 | F46            |                     1153 |
| Pompa kriogeniczna  | R03 F70    |                 1,71475e13 |       4,3e7 | F70            |                   1250,2 |
| Sonda Kuipera       | R03 F91    |                  1,9855e16 |        2e10 | F91            |                   1327,8 |

Ceny generatorów epokowych rosną o 15% za sztukę. Pozostałe generatory zachowują indywidualne tempo wzrostu cen. Utrzymałem premiowanie poziomów 10–5000.

## Odtworzenie

```sh
cd godot
godot --headless --script tests/era_balance.gd
godot --headless --script tests/era_sim.gd -- free 4 600 42 baseline
godot --headless --script tests/era_sim.gd -- free 4 600 42
godot --headless --script tests/era_sim.gd -- production 4 600 42
```

Argumenty symulacji określają kolejno wariant (`free`, `tap`, `production`, `both`), tempo (1, 4 lub 10), czas sesji w sekundach i ziarno RNG. Opcja `baseline` pomija sześć generatorów dodanych po R02 F90. Parametr `estimate` zastępuje indywidualne kliknięcia przybliżeniem na potrzeby szybkiej kalibracji. Wszystkie wyniki tabel pochodzą z dokładnych przebiegów. Pole `recovered_s` dotyczy pierwszej próby po Floodzie. Wartość −1 oznacza brak pomiaru lub nieosiągnięcie połowy poprzedniej produkcji. Wiersz `PURCHASES` podaje szczegóły pierwszego zakupu każdego generatora epokowego, w tym koszt, przyrost PP/s oraz ich iloraz w sekundach. Wiersz `DONE` zawiera rozdział, liczbę zakończonych Flushy i sekundę pierwszego zakupu w bieżącej próbie dla każdego nabytego generatora.

[Test ekonomii](../godot/tests/era_balance.gd) sprawdza 300 Flushy, 12 Floodów, dwa Prestige, 15 generatorów epokowych, zakupy ręczne, MAX i kolejkę AutoBuy, ulepszenia PP, premie GP, nagrody jednorazowe, aktywację obu przedmiotów ×2, limity premii z toalet oraz saldo 1e1000 PP przy zakupie, skoku w czasie i powrocie offline.
