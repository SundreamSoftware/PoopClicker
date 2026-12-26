# Ekonomia kampanii · R01–R04

Przy trzech sesjach po 10 min dziennie i 4 kliknięciach/s gracz bez reklam i zakupów za GTP osiągnął **R03 F100 po 45,34 dniach** i **R04 F100 po 56,33 dniach** od założenia konta. Rozdział R04 zajął **10 dni 23 godz. 54 min**, w tym **5 godz. 24 min aktywnej gry**. Poprzedni rozdział przy tym samym profilu zajął 6 godz. 14 min 10 s.

## Symulacja

[Symulator](../godot/tests/era_sim.gd) uruchamia w Godot 4.7.2 właściwe operacje gry `tick`, `tap`, `buy`, `flush` i `prestige`. Sesje zaczynają się co 8 godzin. Każde 10 sekund obejmuje 6 sekund klikania i 4 sekundy przerwy. Gracz wykonuje do trzech zakupów w cyklu, w tym do dwóch ulepszeń PP. Kupuje przez MAX najwyższe dostępne generatory. Próg sprawdza co 10 sekund i przy powrocie. Prestige wykonuje od razu. Odbiera przychód offline, pomija wydarzenia, reklamy, nagrody za osiągnięcia, wyposażenie oraz wydawanie GP i GTP.

Dni obejmują przerwy między sesjami, a minuty tylko aktywną grę. Różnice liczę przed zaokrągleniem. Każdy pomiar obejmuje całą trasę od nowego konta, z jedną strategią zakupów. W ośmiu przebiegach porównałem łącznie 2400 przejść do R03 F100 z wersją `35cb0331` z PR #39. Czasy, cele PP i raportowane PP/s pozostały identyczne.

| Sesje dziennie | Kliknięcia/s | Premia testowa | Ziarno | Dni do R01 F100 | Dni do R02 F100 | Dni do R03 F100 | Dni do R04 F100 | Minuty w R04 | Minuty łącznie |
| -------------- | ------------ | -------------- | -----: | --------------: | --------------: | --------------: | --------------: | -----------: | -------------: |
| 3 × 10 min     | 1            | brak           |     42 |           24,00 |           40,34 |           54,34 |           66,67 |        370,5 |         2009,2 |
| 3 × 10 min     | 4            | brak           |     42 |           18,67 |           33,00 |           45,34 |           56,33 |          324 |           1690 |
| 3 × 10 min     | 10           | brak           |     42 |           17,33 |           29,33 |           40,00 |           49,34 |        284,7 |         1486,5 |
| 3 × 5 min      | 4            | brak           |     42 |           33,33 |           59,33 |           81,33 |          101,00 |          295 |           1515 |
| 3 × 10 min     | 4            | klik +50%      |     42 |           18,33 |           31,00 |           42,34 |           52,34 |        303,5 |         1577,3 |
| 3 × 10 min     | 4            | produkcja +50% |     42 |           15,67 |           26,34 |           36,34 |           45,33 |        263,8 |           1360 |
| 3 × 10 min     | 4            | oba +50%       |     42 |           14,00 |           24,34 |           33,67 |           42,01 |        248,5 |         1267,5 |
| 3 × 10 min     | 4            | brak           |      7 |           18,67 |           32,67 |           45,00 |           55,67 |          324 |           1680 |

Premie +50% to scenariusze porównawcze z mnożnikiem działającym podczas całej kampanii. Przy ziarnie 42 i 4 kliknięciach/s w trzech sesjach po 10 min dziennie premia za klikanie skróciła czas aktywny o 112,7 min, a premia za produkcję o 330 min. Udział PP/s w kliknięciu otrzymuje mnożnik tylko raz. Ceny GTP i przedmioty pozostały bez zmian.

## Kalibracja generatorów R04

Porównałem trzy wersje tej samej trasy przy 4 kliknięciach/s, trzech sesjach po 10 min i ziarnie 42. Wariant odniesienia udostępnia R04 z katalogiem generatorów z PR #39. Pierwszą wycenę pięciu nowych generatorów oparłem na bazowych cenach i produkcji odpowiednich generatorów z R03. W obu wycenach działa mnożnik kosztu R04.

| Wariant             | Dni do R04 F100 | Minuty aktywne do R04 F100 | Minuty aktywne w R04 |
| ------------------- | --------------: | -------------------------: | -------------------: |
| Bez generatorów R04 |           57,67 |                       1730 |                  364 |
| Pierwsza wycena     |           56,34 |                     1693,8 |                327,8 |
| Wersja po korekcie  |           56,33 |                       1690 |                  324 |

Po korekcie przejście R04 zajęło o 40 min mniej aktywnej gry niż bez nowych generatorów i o 3 min 50 s mniej niż przy pierwszej wycenie.

Czas zwrotu to koszt pierwszego zakupu przez MAX podzielony przez przyrost PP/s w chwili tego zakupu. Uwzględnia wszystkie sztuki z transakcji. Pomija dochód z klikania, przyszłe zmiany mnożników i przychód offline. Ostatnia kolumna pokazuje aktywne sekundy od zakupu do następnego Flusha.

| Generator              | Cena sztuki przed (PP) | Cena sztuki po (PP) | Bazowe PP/s przed | Bazowe PP/s po | Zwrot przed | Zwrot po | Do Flusha po zakupie |
| ---------------------- | ---------------------: | ------------------: | ----------------: | -------------: | ----------: | -------: | -------------------: |
| Napęd fotonowy         |             47 155,625 |          36 867,125 |               1,2 |              2 |     20,15 s |   9,45 s |                 30 s |
| Filtr symbiotyczny     |             23 149 125 |        20 148 312,5 |               190 |            195 |     29,33 s |  21,03 s |                110 s |
| Holownik portowy       |           1,6290125e11 |       1,50040625e11 |           160 000 |        180 000 |     12,53 s |  14,18 s |                 60 s |
| Elektrownia gwiezdna   |           1,6290125e14 |       1,41466875e14 |        43 000 000 |     48 000 000 |     10,43 s |   8,93 s |                 50 s |
| Przekaźnik galaktyczny |            1,886225e17 |       1,75761875e17 |              2e10 |        2,15e10 |     10,11 s |   3,71 s |                 60 s |

Największą korektę zastosowałem do napędu fotonowego. Bazowa cena spadła z 55 do 43 PP przed przemnożeniem przez koszt rozdziału, a bazowa produkcja wzrosła z 1,2 do 2 PP/s. Dzięki temu zakup zwrócił się w czasie krótszym niż jeden 10-sekundowy cykl. Pierwszy zakup filtra nastąpił przy F20 zamiast F21. W próbie po F45 symulator kupił holownik po 260 s wobec 300 s w pierwszej wycenie. Czas zwrotu holownika wydłużył się o 1,65 s. Cena spadła o 8%, a przyrost PP/s w momencie zakupu zmalał o 19%. Gracz miał jednak 60 s do kolejnego Flusha zamiast 40 s.

W każdym z ośmiu przebiegów gracz kupił wszystkie pięć nowych generatorów. W 39 z 40 pierwszych transakcji czas zwrotu przy stałym PP/s był krótszy niż czas aktywny pozostały do następnego Flusha. Dotyczy to również wszystkich pięciu zakupów przy 10 kliknięciach/s.

Wyjątkiem był filtr przy premii +50% do klikania. Zakup nastąpił 10 s przed końcem sesji przy szacowanym czasie zwrotu 25,23 s. Do F21 minęło łącznie 28 210 s. Gracz odebrał dochód z 7 godz. 50 min przerwy przy efektywności offline 60%.

## Postęp i odbudowa produkcji

[Krzywa kosztów](../godot/data/balance/era_economy.json) wiąże cele z przychodem brutto. Pomiędzy progami wzrost jest geometryczny. Każdy Prestige mnoży ceny i cele PP przez 9,5, a przychód przez 10. W R04 oznacza to ×857,375 dla kosztów i ×1000 dla przychodu. Trwała premia za pierwsze F100 daje dodatkowo ×1,5, a łącznie 15 GP daje ×1,3. Gracz potrzebuje 685 900 PP do F1 w R04 i 1,71475e21 PP do F100. Każdy Flush przyznaje 1 FP i zeruje stan generatorów. Flood dodatkowo zeruje ulepszenia PP i daje ×1,5 do końca rozdziału. Premie z płytek i turbiny uwzględniają najwyżej 15 toalet bieżącego rozdziału.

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
| R04 F100 |         56,33 |                     1690 |                              — |                limit |

W głównym przebiegu gracz kupował pierwszy generator w ciągu 10 s od resetu, a przy 1 kliknięciu/s w ciągu 30 s. Po resecie bez zakupu generatora gracz nie gromadzi przychodu offline. Po Floodzie przy R04 F70 symulator zdążył kupić tylko wcześniejsze generatory i osiągnął kolejny próg dzięki dochodowi offline przed odzyskaniem połowy poprzedniej produkcji. Pierwszą elektrownię kupił przy F71. Przekaźnik kupił przy F92, dopiero po odblokowaniu ostatniego podstawowego generatora.

Na nowym koncie R02 F25 zwiększa efektywność offline z 50% do 60%. R02 F50 odblokowuje dodatkowe miejsce na kontrakt i daje 100 GTP poza limitem dziennym. R02 F75 odblokowuje efekt kliknięcia. R02 F100 daje kostium i 150 GTP, a R03 F50 ramkę i 250 GTP. Każdy z sześciu progów od R02 F25 do R03 F50, w tym R03 F25, zwiększa też liczbę tytułów. Nagrody zależą od łącznej liczby Flushy. W R04 gracz nie otrzymuje ich ponownie.

## Dostępność generatorów i ulepszeń

Katalog zawiera 22 podstawowe generatory, 4 generatory z gałęzi rur i 20 generatorów epokowych. W każdym rozdziale odblokowuje się 5 właściwych mu generatorów epokowych. Ostatni podstawowy generator jest dostępny od F92. Gracz kupił go w R01 przy F95, po 540 min aktywnej gry. W każdym rozdziale przy F100 przyznałem testowe saldo PP i kupiłem pierwszy poziom wszystkich 56 ulepszeń PP. Ostatnie dwa progi wynoszą F92 i F95. Ceny 37 węzłów Royal Flush pozostają bez zmian. Cena każdego generatora epokowego rośnie o 15% za sztukę.

| Generator epokowy      | Dostępność | Cena pierwszej sztuki w PP | Bazowe PP/s | Pierwszy zakup | Minuty aktywne od startu |
| ---------------------- | ---------- | -------------------------: | ----------: | -------------: | -----------------------: |
| Zbieracz liści         | R01 F0     |                         45 |        0,55 |             F0 |                      0,3 |
| Budowniczy kanałów     | R01 F20    |                      6 000 |          40 |            F20 |                    137,3 |
| Czeladnik bednarza     | R01 F45    |                      5,5e8 |     270 000 |            F45 |                    280,3 |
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

## Odtworzenie

```sh
cd godot
godot --headless --script tests/era_balance.gd
godot --headless --script tests/era_sim.gd -- free 4 600 42 baseline
godot --headless --script tests/era_sim.gd -- free 4 600 42
godot --headless --script tests/era_sim.gd -- production 4 600 42
```

Argumenty symulacji określają kolejno wariant (`free`, `tap`, `production`, `both`), tempo (1, 4 lub 10), czas sesji w sekundach i ziarno RNG. Opcja `baseline` pomija pięć generatorów R04. Aby odtworzyć pierwszą wycenę, w osobnej kopii projektu ustaw w `data/balance/era_economy.json` dla każdego generatora z rozdziału 4 pola `baseCost` i `baseProduction` jak dla generatora z rozdziału 3 o tym samym progu F i uruchom wariant `free 4 600 42`. Parametr `estimate` zastępuje indywidualne kliknięcia przybliżeniem na potrzeby szybkiej kalibracji. Wszystkie wyniki tabel pochodzą z dokładnych przebiegów.

Pole `recovered_s` dotyczy pierwszej próby po Floodzie. Wartość −1 oznacza brak pomiaru lub nieosiągnięcie połowy poprzedniej produkcji. Wiersz `PURCHASES` podaje szczegóły pierwszego zakupu każdego generatora epokowego, w tym koszt, przyrost PP/s oraz ich iloraz w sekundach. Wiersz `DONE` zawiera rozdział, liczbę zakończonych Flushy i sekundę pierwszego zakupu w bieżącej próbie dla każdego nabytego generatora.

[Test ekonomii](../godot/tests/era_balance.gd) sprawdza 400 Flushy, 16 Floodów, trzy Prestige, 20 generatorów epokowych, zakupy ręczne, MAX i kolejkę AutoBuy, ulepszenia PP, premie GP, nagrody jednorazowe, aktywację obu przedmiotów ×2, limity premii z toalet oraz saldo 1e1000 PP przy zakupie, skoku w czasie i powrocie offline.
