# Poop Clicker 1.4 · test retencji

## Karty w grze

Karta zajmuje miejsce paska celów na ekranie gry. Dotknięcie otwiera pozycję w sklepie. Dopiero osobny przycisk z ceną rozpoczyna zakup. Cena pochodzi z bieżącego katalogu Play. Brak produktu lub połączenia ze sklepem wyłącza jego kartę. W ustawieniach opcja **Nie pokazuj ofert** wyłącza karty i oznaczenie sklepu. Sklep otwierany ręcznie pozostaje dostępny.

| Priorytet       | Warunek                                                                                                                                                               |
| --------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Starter Pack    | Znacznik od drugiego spłukania, karta od trzeciego, tylko w pierwotnym oknie 72 h.                                                                                    |
| Usuń reklamy    | Trzy obejrzane reklamy w jednym dniu UTC. Wlicza się uzyskanie nagrody z SDK albo zamknięcie wyświetlonej reklamy pełnoekranowej. Produkt usuwa reklamy po spłukaniu. |
| Plumber Premium | Trzykrotny odbiór nagrody na limicie offline. Karta pokazuje faktyczną liczbę dodatkowych godzin do limitu 24 h.                                                      |
| Auto-Buy I      | 100 ręcznych transakcji generatorów. Zakup zbiorczy liczy się raz. Automatyzacja i ulepszenia są pomijane.                                                            |
| Plumber Pass    | Raz w bieżącym sezonie po odblokowaniu od 10. spłukania. Karta i sklep pokazują moment wygaśnięcia w UTC.                                                             |

Jedna karta może pojawić się w ciągu 24 godzin, a trzy w ciągu kolejnych siedmiu dni. Limity są kroczące i obejmują wszystkie produkty łącznie. Po wyświetleniu dana karta nie wraca. Wyjątkiem jest nowy sezon przepustki. Reguła dotyczy kart, znacznik sklepu sygnalizuje dostępność Starter Packu.

Karty są wyłączone w pierwszych 10 minutach aktywnej gry, podczas combo, frenzy, wydarzeń i bossa, w czasie reklamy, okna dialogowego, nagród offline i Daily Dump. Po przegranej obowiązuje 60 sekund przerwy. Zegar jest lokalny. Reguły korzystają z lokalnego zapisu również przy wyłączonej analityce.

## Dane do zebrania

Plan z audytu przewiduje 12 uczestników i 14 dni. Uczestnictwo w teście nie włącza analityki. W [konfiguracji wydania](../PLAY_INTERNAL_PL.md) sprawdź właściwy projekt Firebase, zgodę UMP, oddzielną zgodę na Analytics i jej wycofanie. Przed dystrybucją porównaj tekst polityki z wersją opublikowaną i deklaracją danych w Play Console. Wersja lokalna nie zawiera identyfikatorów kont testujących.

| Zdarzenia                                                   | Co mierzą                                                                                                                                                  |
| ----------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| pc_activity                                                 | Start po zgodzie, minuta aktywności, przejście w tło i powrót. Liczba ręcznych tapnięć i czas w próbce, czas gry, numer sesji, saldo GTP, cykl i Flush.    |
| pc_flush_result                                             | Numer spłukania, czas rundy i łączny czas aktywny w sekundach, FP, cykl i GTP.                                                                             |
| pc_ad_impression, pc_rewarded_view, pc_rewarded_ad_complete | Wyświetlenie, uzyskanie nagrody według SDK i skuteczne przyznanie jej w grze. Natychmiastowe bonusy Premium bez reklamy nie zwiększają liczników obejrzeń. |
| pc_offer_shown, pc_offer_open, pc_offer_dismiss             | Wyświetlenie karty, wejście do sklepu i zamknięcie.                                                                                                        |
| pc_iap_success                                              | Zweryfikowany zakup po zapisie, produkt, Flush i czas gry. Przywrócenia oraz powtórki są pomijane.                                                         |

## Lokalny raport

Z własnego eksportu Firebase wybierz uczestników i jedną wersję testową. Przygotuj kompletne dzienne dane, bez nakładających się eksportów częściowych. Do skryptu przekaż NDJSON z jednym zdarzeniem na wiersz. Wymagane są pola user_pseudo_id, event_timestamp w mikrosekundach, event_name oraz tablica event_params z parami key i value.int_value lub value.string_value. Zachowaj tylko wymienione zdarzenia. Surowe dane trzymaj poza repozytorium i nie wklejaj ich na czat. Raport zapisuje wyłącznie statystyki zagregowane. Skrypt nie łączy się z usługami zewnętrznymi.

Uruchom w katalogu głównym repozytorium. Ustaw zmienne środowiskowe LAST_COMPLETE_UTC_DAY na ostatni pełny dzień obserwacji w formacie RRRR-MM-DD oraz PRIVATE_EVENTS na ścieżkę do pliku wejściowego.

```bash
mkdir -p artifacts
python3 tools/play/retention.py --through "$LAST_COMPLETE_UTC_DAY" < "$PRIVATE_EVENTS" > artifacts/retention.json
```

- Jednostką jest instalacja z danymi po zgodzie. Lejek nowych graczy obejmuje wyłącznie instalacje obserwowane od pierwszej sesji przed Flush 1. Przerwa co najmniej 30 minut między próbkami aktywności rozpoczyna nową sesję. Nagłe zamknięcie aplikacji może skrócić ostatnią próbkę.
- D1, D7 i D30 oznaczają powrót w konkretnym dniu UTC od pierwszej obserwacji. Brak pełnego okresu wyklucza instalację z mianownika. Wartość null oznacza brak podstaw do obliczenia wskaźnika. D30 wymaga dłuższej obserwacji niż test 14-dniowy.
- Czasy F1, F10 i F25 dotyczą pierwszego cyklu. Osobno raportowane są brak kolejnej sesji w ciągu siedmiu dni od F25, nieosiągnięcie F50 w tym czasie i brak powrotu po pierwszej reklamie pełnoekranowej. Podział D1 i D7 według liczby takich reklam w pierwszej sesji pokazuje korelację. Dłuższa gra zwiększa szansę na kolejną reklamę.
- Konwersja Starter Packu obejmuje wszystkie obserwowane instalacje z F2 i pełnym oknem 72 godzin. Otwarcia karty są liczone osobno. Czas pierwszego zakupu jest mierzony w aktywnych sekundach gry. Ukończenia reklam za nagrodę dzielone są przez liczbę ich wyświetleń. Flaga rewarded_unmatched sygnalizuje nadmiar ukończeń nad wyświetleniami.
- Mediana tempa tapowania obejmuje ręczne kliknięcia na sekundę aktywnej gry. Dla każdej instalacji aktywnej w ostatnim pełnym dniu UTC raport pobiera ostatnie zaobserwowane saldo. Flaga gtp_at_least_2000 wskazuje medianę co najmniej 2000 GTP. To lokalny wynik analizy, bez wysyłki powiadomień.
