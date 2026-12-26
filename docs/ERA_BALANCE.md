# Ekonomia kampanii · R01–R05

Przy trzech sesjach po 10 min dziennie i 4 kliknięciach/s gracz bez reklam i zakupów za GTP osiągnął **R04 F100 po 56,33 dniach** i **R05 F100 po 65,67 dniach** od założenia konta. Rozdział R05 zajął **9 dni 8 godz. 5 min 30 s**, w tym **4 godz. 45 min 30 s aktywnej gry**. Poprzedni rozdział przy tym samym profilu zajął 5 godz. 24 min.

## Symulacja

[Symulator](../godot/tests/era_sim.gd) uruchamia w Godot 4.7.2 właściwe operacje gry `tick`, `tap`, `buy`, `flush` i `prestige`. Sesje zaczynają się co 8 godzin. Każde 10 sekund obejmuje 6 sekund klikania i 4 sekundy przerwy. Gracz wykonuje do trzech zakupów w cyklu, w tym do dwóch ulepszeń PP. Kupuje przez MAX najwyższe dostępne generatory. Próg sprawdza co 10 sekund i przy powrocie. Prestige wykonuje od razu. Odbiera przychód offline, pomija wydarzenia, reklamy, nagrody za osiągnięcia, wyposażenie oraz wydawanie GP i GTP.

Dni obejmują przerwy między sesjami, a minuty tylko aktywną grę. Różnice liczę przed zaokrągleniem. Każdy pomiar obejmuje całą trasę od nowego konta, z jedną strategią zakupów. W ośmiu przebiegach porównałem łącznie 3200 przejść do R04 F100 z wersją `49a29715` z PR #40. Czasy, cele PP i raportowane PP/s pozostały identyczne.

| Sesje dziennie | Kliknięcia/s | Premia testowa | Ziarno | Dni do R01 F100 | Dni do R02 F100 | Dni do R03 F100 | Dni do R04 F100 | Dni do R05 F100 | Minuty w R05 | Minuty łącznie |
| -------------- | ------------ | -------------- | -----: | --------------: | --------------: | --------------: | --------------: | --------------: | -----------: | -------------: |
| 3 × 10 min     | 1            | brak           |     42 |           24,00 |           40,34 |           54,34 |           66,67 |           77,34 |        318,2 |         2327,3 |
| 3 × 10 min     | 4            | brak           |     42 |           18,67 |           33,00 |           45,34 |           56,33 |           65,67 |        285,5 |         1975,5 |
| 3 × 10 min     | 10           | brak           |     42 |           17,33 |           29,33 |           40,00 |           49,34 |           57,67 |        251,8 |         1738,3 |
| 3 × 5 min      | 4            | brak           |     42 |           33,33 |           59,33 |           81,33 |          101,00 |          118,00 |        256,7 |         1771,7 |
| 3 × 10 min     | 4            | klik +50%      |     42 |           18,33 |           31,00 |           42,34 |           52,34 |           61,34 |        267,2 |         1844,5 |
| 3 × 10 min     | 4            | produkcja +50% |     42 |           15,67 |           26,34 |           36,34 |           45,33 |           53,00 |        233,5 |         1593,5 |
| 3 × 10 min     | 4            | oba +50%       |     42 |           14,00 |           24,34 |           33,67 |           42,01 |           49,67 |        230,2 |         1497,7 |
| 3 × 10 min     | 4            | brak           |      7 |           18,67 |           32,67 |           45,00 |           55,67 |           65,34 |          286 |           1966 |

Premie +50% to scenariusze porównawcze z mnożnikiem działającym podczas całej kampanii. Przy ziarnie 42 i 4 kliknięciach/s w trzech sesjach po 10 min dziennie premia za klikanie skróciła czas aktywny o 131 min, a premia za produkcję o 382 min. Udział PP/s w kliknięciu otrzymuje mnożnik tylko raz. Ceny GTP i przedmioty pozostały bez zmian.

## Kalibracja generatorów R05

Porównałem trzy wersje tej samej trasy przy 4 kliknięciach/s, trzech sesjach po 10 min i ziarnie 42. Wariant odniesienia udostępnia R05 z katalogiem generatorów z PR #40. Pierwszą wycenę pięciu nowych generatorów oparłem na bazowych cenach i produkcji odpowiednich generatorów z R04. W obu wycenach działa mnożnik kosztu R05.

| Wariant             | Dni do R05 F100 | Minuty aktywne do R05 F100 | Minuty aktywne w R05 |
| ------------------- | --------------: | -------------------------: | -------------------: |
| Bez generatorów R05 |           67,33 |                       2020 |                  330 |
| Pierwsza wycena     |           66,34 |                     1993,8 |                303,8 |
| Wersja po korekcie  |           65,67 |                     1975,5 |                285,5 |

Po korekcie przejście R05 zajęło o 44 min 30 s mniej aktywnej gry niż bez nowych generatorów. Względem pierwszej wyceny gracz zaoszczędził 18 min 20 s.

Czas zwrotu to koszt pierwszego zakupu przez MAX podzielony przez przyrost PP/s w chwili tego zakupu. Uwzględnia wszystkie sztuki z transakcji. Pomija dochód z klikania, przyszłe zmiany mnożników i przychód offline. Ostatnia kolumna pokazuje aktywne sekundy od zakupu do następnego Flusha.

| Generator             | Cena sztuki przed (PP) | Cena sztuki po (PP) | Bazowe PP/s przed | Bazowe PP/s po | Zwrot przed | Zwrot po | Do Flusha po zakupie |
| --------------------- | ---------------------: | ------------------: | ----------------: | -------------: | ----------: | -------: | -------------------: |
| Radioteleskop         |           350 237,6875 |        317 657,4375 |                 2 |            2,4 |      8,34 s |   6,30 s |                 20 s |
| Dynamo pulsara        |         191 408 968,75 |       122 175 937,5 |               195 |            290 |     20,23 s |   9,55 s |                 90 s |
| Turbina pływowa       |        1,4253859375e12 |       1,14030875e12 |           180 000 |        225 000 |      9,48 s |   6,07 s |                 60 s |
| Wirnik plazmowy       |        1,3439353125e15 |      1,058858125e15 |        48 000 000 |     54 000 000 |      6,49 s |   4,81 s |                 60 s |
| Kolektor grawitacyjny |        1,6697378125e18 |          1,30321e18 |           2,15e10 |        2,45e10 |      4,48 s |   3,08 s |                 40 s |

Przy pierwszej wycenie najdłużej zwracał się zakup dynama pulsara. Obniżyłem bazową cenę z 23 500 do 15 000 PP i zwiększyłem produkcję ze 195 do 290 PP/s. Zwrot skrócił się z 20,23 do 9,55 s. Po korekcie w głównej symulacji gracz kupił każdy z pięciu generatorów w tej samej próbie, w której go odblokował. Wirnik plazmowy kupił przy F70 zamiast przy F71.

Porównałem cztery warianty korekty cen i produkcji z tego samego zapisu R04 F100. Wybrałem ten, w którym wszystkie pięć zakupów zwróciło się przed kolejnym Flushem, a po każdym z czterech Floodów gracz odzyskał połowę wcześniejszej produkcji już w pierwszej próbie. W pozostałych trzech wariantach co najmniej raz osiągnął następny próg przed odbudową 50% PP/s. Wyniki wybranego wariantu sprawdziłem ponownie od nowego konta.

W ośmiu przebiegach gracz kupił wszystkie pięć generatorów R05. W 35 z 40 przypadków pierwszy zakup nastąpił przy tym samym F co odblokowanie. We wszystkich 40 przypadkach czas zwrotu przy stałym PP/s był krótszy niż czas aktywny pozostały do kolejnego Flusha.

## Postęp i odbudowa produkcji

[Krzywa kosztów](../godot/data/balance/era_economy.json) wiąże cele z przychodem brutto. Pomiędzy progami wzrost jest geometryczny. Każdy Prestige mnoży ceny i cele PP przez 9,5, a przychód przez 10. W R05 oznacza to ×8145,0625 dla kosztów i ×10 000 dla przychodu. Trwała premia za pierwsze F100 daje dodatkowo ×1,5, a łącznie 20 GP daje ×1,4. Gracz potrzebuje 6 516 050 PP do F1 w R05 i 1,6290125e22 PP do F100. Każdy Flush przyznaje 1 FP i zeruje stan generatorów. Flood dodatkowo zeruje ulepszenia PP i daje ×1,5 do końca rozdziału. Premie z płytek i turbiny uwzględniają najwyżej 15 toalet bieżącego rozdziału.

| Próg     | Dni od startu | Minuty aktywne od startu | Powrót do 50% PP/s po Floodzie | Czas następnej próby |
| -------- | ------------: | -----------------------: | -----------------------------: | -------------------: |
| R01 F20  |          4,33 |                      130 |                          270 s |                600 s |
| R01 F45  |          9,00 |                      270 |                          600 s |                650 s |
| R01 F70  |         13,33 |                      400 |                          530 s |                600 s |
| R01 F91  |         17,00 |                    510,3 |     poniżej 50% do końca próby |                580 s |
| R01 F100 |         18,67 |                      570 |                              — |                 70 s |
| R02 F20  |         21,34 |                    649,2 |                           70 s |                190 s |
| R02 F45  |         24,34 |                      739 |                          350 s |                400 s |
| R02 F70  |         28,33 |                      850 |                          520 s |                580 s |
| R02 F91  |         31,33 |                      940 |                          500 s |                590 s |
| R02 F100 |         33,00 |                    991,8 |                              — |                 60 s |
| R03 F20  |         35,33 |                     1060 |                          130 s |                430 s |
| R03 F45  |         38,00 |                   1144,2 |                          350 s |                380 s |
| R03 F70  |         41,34 |                   1244,8 |                          320 s |                360 s |
| R03 F91  |         44,00 |                     1320 |                          370 s |                520 s |
| R03 F100 |         45,34 |                     1366 |                              — |                 50 s |
| R04 F20  |         47,33 |                     1420 |                          220 s |                380 s |
| R04 F45  |         49,67 |                     1497 |                          290 s |                320 s |
| R04 F70  |         52,67 |                   1583,5 |     poniżej 50% do końca próby |                390 s |
| R04 F91  |         55,00 |                   1654,5 |                          330 s |                350 s |
| R04 F100 |         56,33 |                     1690 |                              — |                 40 s |
| R05 F20  |         57,67 |                     1740 |                          230 s |                300 s |
| R05 F45  |         60,00 |                     1800 |                          240 s |                390 s |
| R05 F70  |         62,34 |                     1878 |                          270 s |                320 s |
| R05 F91  |         64,67 |                     1940 |                          330 s |                440 s |
| R05 F100 |         65,67 |                   1975,5 |                              — |                limit |

Po przekroczeniu progów F45 i F70 w pierwszej wycenie symulator nie odzyskał 50% PP/s przed kolejnym Flushem. Po zmianie odzyskał połowę produkcji odpowiednio w 240 i 270 s. Najdłużej trwała odbudowa po F91. Osiągnięcie połowy poprzedniej produkcji zajęło 330 s, a do następnego Flusha zostało jeszcze 110 s.

W głównym przebiegu gracz kupował pierwszy generator w ciągu 10 s od resetu, a przy 1 kliknięciu/s w ciągu 30 s. Po resecie bez zakupu generatora gracz nie gromadzi przychodu offline.

Na nowym koncie R02 F25 zwiększa efektywność offline z 50% do 60%. R02 F50 odblokowuje dodatkowe miejsce na kontrakt i daje 100 GTP poza limitem dziennym. R02 F75 odblokowuje efekt kliknięcia. R02 F100 daje kostium i 150 GTP, a R03 F50 ramkę i 250 GTP. Każdy z sześciu progów od R02 F25 do R03 F50, w tym R03 F25, zwiększa też liczbę tytułów. Nagrody zależą od łącznej liczby Flushy. W R04 i R05 gracz nie otrzymuje ich ponownie.

## Dostępność generatorów i ulepszeń

Katalog zawiera 22 podstawowe generatory, 4 generatory z gałęzi rur i 25 generatorów epokowych. W każdym rozdziale odblokowuje się 5 właściwych mu generatorów epokowych. Ostatni podstawowy generator jest dostępny od F92. Gracz kupił go w R01 przy F95, po 540 min aktywnej gry. W każdym rozdziale przy F100 przyznałem testowe saldo PP i kupiłem pierwszy poziom wszystkich 56 ulepszeń PP. Ostatnie dwa progi wynoszą F92 i F95. Ceny 37 węzłów Royal Flush pozostają bez zmian. Cena każdego generatora epokowego rośnie o 15% za sztukę.

| Generator epokowy      | Dostępność | Cena pierwszej sztuki w PP | Bazowe PP/s | Pierwszy zakup | Minuty aktywne od startu |
| ---------------------- | ---------- | -------------------------: | ----------: | -------------: | -----------------------: |
| Zbieracz liści         | R01 F0     |                         45 |        0,55 |             F0 |                      0,3 |
| Budowniczy kanałów     | R01 F20    |                      6 000 |          40 |            F20 |                    137,3 |
| Czeladnik bednarza     | R01 F45    |                550 000 000 |     270 000 |            F45 |                    280,3 |
| Mistrz fajansu         | R01 F70    |                       6e11 |  95 000 000 |            F71 |                      417 |
| Królewski hydraulik    | R01 F91    |                       9e14 |      5,3e10 |            F92 |                    526,8 |
| Maszynista parowy      | R02 F0     |                      617,5 |           1 |             F1 |                    571,3 |
| Pompa tłokowa          | R02 F20    |                    456 000 |         235 |            F20 |                    650,7 |
| Ekipa remontowa        | R02 F45    |                     3,04e9 |     185 000 |            F45 |                    744,8 |
| Technik ciśnieniowy    | R02 F70    |                    2,09e12 |  43 000 000 |            F70 |                    858,8 |
| Inżynier rakietowy     | R02 F91    |                   2,375e15 |     1,95e10 |            F91 |                      949 |
| Mechanik orbitalny     | R03 F0     |                   4 963,75 |         1,2 |             F0 |                    992,3 |
| Księżycowy górnik      | R03 F20    |                  2 436 750 |         190 |            F20 |                   1065,2 |
| Marsjański agronom     | R03 F45    |                 1,71475e10 |     160 000 |            F46 |                     1153 |
| Pompa kriogeniczna     | R03 F70    |                 1,71475e13 |  43 000 000 |            F70 |                   1250,2 |
| Sonda Kuipera          | R03 F91    |                  1,9855e16 |        2e10 |            F91 |                   1327,8 |
| Napęd fotonowy         | R04 F0     |                 36 867,125 |           2 |             F0 |                   1366,3 |
| Filtr symbiotyczny     | R04 F20    |               20 148 312,5 |         195 |            F20 |                   1424,5 |
| Holownik portowy       | R04 F45    |              1,50040625e11 |     180 000 |            F45 |                   1501,3 |
| Elektrownia gwiezdna   | R04 F70    |              1,41466875e14 |  48 000 000 |            F71 |                     1593 |
| Przekaźnik galaktyczny | R04 F91    |              1,75761875e17 |     2,15e10 |            F92 |                   1662,7 |
| Radioteleskop          | R05 F0     |               317 657,4375 |         2,4 |             F0 |                   1690,3 |
| Dynamo pulsara         | R05 F20    |              122 175 937,5 |         290 |            F20 |                   1743,5 |
| Turbina pływowa        | R05 F45    |              1,14030875e12 |     225 000 |            F45 |                   1805,5 |
| Wirnik plazmowy        | R05 F70    |             1,058858125e15 |  54 000 000 |            F70 |                   1882,3 |
| Kolektor grawitacyjny  | R05 F91    |                 1,30321e18 |     2,45e10 |            F91 |                   1946,7 |

## Odtworzenie

```sh
cd godot
godot --headless --script tests/era_balance.gd
godot --headless --script tests/era_sim.gd -- free 4 600 42 baseline
godot --headless --script tests/era_sim.gd -- free 4 600 42
godot --headless --script tests/era_sim.gd -- production 4 600 42
```

Argumenty symulacji określają kolejno wariant (`free`, `tap`, `production`, `both`), tempo (1, 4 lub 10), czas sesji w sekundach i ziarno RNG. Opcja `baseline` pomija pięć generatorów R05. Aby odtworzyć pierwszą wycenę, w osobnej kopii projektu ustaw w `data/balance/era_economy.json` dla każdego generatora z rozdziału 5 pola `baseCost` i `baseProduction` jak dla generatora z rozdziału 4 o tym samym progu F i uruchom wariant `free 4 600 42`. Parametr `estimate` zastępuje indywidualne kliknięcia przybliżeniem na potrzeby szybkiej kalibracji. Wszystkie wyniki tabel pochodzą z dokładnych przebiegów.

Pole `recovered_s` dotyczy pierwszej próby po Floodzie. Wartość −1 oznacza brak pomiaru lub nieosiągnięcie połowy poprzedniej produkcji. Wiersz `PURCHASES` podaje szczegóły pierwszego zakupu każdego generatora epokowego, w tym koszt, przyrost PP/s oraz ich iloraz w sekundach. Wiersz `DONE` zawiera rozdział, liczbę zakończonych Flushy i sekundę pierwszego zakupu w bieżącej próbie dla każdego nabytego generatora.

[Test ekonomii](../godot/tests/era_balance.gd) sprawdza 500 Flushy, 20 Floodów, cztery Prestige, 25 generatorów epokowych, zakupy ręczne, MAX i kolejkę AutoBuy, ulepszenia PP, premie GP, nagrody jednorazowe, aktywację obu przedmiotów ×2, limity premii z toalet oraz saldo 1e1000 PP przy zakupie, skoku w czasie i powrocie offline.
