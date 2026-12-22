# Poop Clicker • konfiguracja Google Play Internal Testing

Pakiet `pl.sundreamsoftware.poopclicker`. Ścieżka `internal`. Samo otwarcie lub scalenie PR nie publikuje gry. Wydanie uruchamia się ręcznie z ostatniego commita `master`. Wersja ze sklepu wymaga własnego konta Play, własnych jednostek AdMob i własnego projektu Firebase. Play Games oraz synchronizacja zapisów między kontami pozostają wyłączone.

## 1. Przed zmianą czegokolwiek

1. W [Google Play Console](https://play.google.com/console/) otwórz istniejącą aplikację, sprawdź nazwę pakietu i wszystkie wcześniejsze ścieżki. Nie zakładaj drugiej aplikacji. Zapisz najwyższy użyty `versionCode` z eksploratora pakietów, również dla nieaktywnych wydań. Wartość jest dolną granicą dla CI.
2. W sekcji integralności aplikacji odszukaj dwa certyfikaty. **Upload key certificate** służy do sprawdzania keystore w pipeline. **App signing key certificate** jest używany do konfiguracji Firebase, Play Integrity i ograniczeń klucza API dla instalacji z Play. Wydruk SHA-256 pierwszego nie zastępuje SHA-256 drugiego.
3. Zabezpiecz dotychczasowy keystore przesyłania, jego alias i hasła w szyfrowanym magazynie poza repozytorium. Przed zmianą lub usunięciem starych sekretów sprawdź kopię. GitHub nie udostępnia odczytu wartości zapisanych sekretów. Gdy nie ma oryginału, skorzystaj z procedury [resetowania klucza przesyłania](https://support.google.com/googleplay/android-developer/answer/9842756) i poczekaj na akceptację nowego certyfikatu.
4. Przed udostępnieniem aktualizacji wszyscy użytkownicy wersji Capacitor muszą zachować eksport JSON z ustawień. Przetestuj aktualizację na odrębnym profilu. Godot nie czyta automatycznie WebView localStorage. Nie odinstalowuj starej gry przed eksportem.

## 2. Google Play i płatności

Włącz płatności w profilu sprzedawcy, uzupełnij wymagane dane rozliczeniowe i zaakceptuj wymagane umowy. W **Monetyzacja → Produkty → Produkty jednorazowe** skonfiguruj aktywną opcję zakupu typu Buy, ilość 1, bez dodatkowych ofert dla każdego produktu. Włącz kraje i zatwierdź własne ceny. Gra pobiera lokalne ceny z Play. Brak oferty lub wiele ofert powoduje ukrycie produktu.

| Pełny identyfikator w Play Console | Zawartość | Rozliczenie |
|---|---|---|
| `pl.sundreamsoftware.poopclicker.gtp_small` | 30 GTP, pierwszy zakup 35 GTP | 4,99 zł, zużywalny |
| `pl.sundreamsoftware.poopclicker.gtp_medium` | 80 GTP, pierwszy zakup 92 GTP | 11,99 zł, zużywalny |
| `pl.sundreamsoftware.poopclicker.gtp_large` | 180 GTP, pierwszy zakup 207 GTP | 24,99 zł, zużywalny |
| `pl.sundreamsoftware.poopclicker.gtp_huge` | 380 GTP, pierwszy zakup 437 GTP | 49,99 zł, zużywalny |
| `pl.sundreamsoftware.poopclicker.gtp_mega` | 800 GTP, pierwszy zakup 920 GTP | 99,99 zł, zużywalny |
| `pl.sundreamsoftware.poopclicker.remove_ads` | Wyłączenie reklam pełnoekranowych po Flush | trwały |
| `pl.sundreamsoftware.poopclicker.toilet_tycoon_pack` | Wyłączenie reklam po Flush, skórka i jednorazowo 250 GTP | trwały |
| `pl.sundreamsoftware.poopclicker.convenience_pack` | Przywracanie dotychczasowych uprawnień, w tym Auto-Buy II. Pozycja ukryta w nowym sklepie | trwały |
| `pl.sundreamsoftware.poopclicker.starter_pack` | 150 GTP, King Poop, ×2 przez 2 h, 24 h bez interstitial. Okno zakupu 72 h od drugiego Flush | trwały |
| `pl.sundreamsoftware.poopclicker.auto_buy_1` | Auto-Buy I, generatory. Alternatywnie 800 GTP | trwały |
| `pl.sundreamsoftware.poopclicker.auto_buy_2` | Auto-Buy II, ulepszenia i kolejka. Wymaga poziomu I. Alternatywnie dodatkowe 1500 GTP | trwały |
| `pl.sundreamsoftware.poopclicker.plumber_premium` | +25% produkcji, 100% offline, +4 h limitu, dodatkowy kontrakt, brak interstitial, automatyczny bonus 5 GTP co 30 minut gry do trzech razy dziennie | trwały |
| `pl.sundreamsoftware.poopclicker.mega_bundle` | Premium, obydwa poziomy Auto-Buy i jednorazowo 500 GTP | trwały |
| `pl.sundreamsoftware.poopclicker.plumber_pass` | Płatna ścieżka bieżącego sezonu. Sprawdź datę końca przed zakupem. Bez automatycznego odnowienia | zużywalny |

Zachowaj pięć obecnych identyfikatorów. Wdróż najpierw nowy backend, następnie klienta. W istniejących opcjach zakupu ustaw ceny dla Polski zgodne z tabelą bez przeliczania pozostałych regionów. Cena w grze pochodzi z Google Play. Zmiana obejmuje również starsze instalacje. Do czasu zakończenia migracji unikaj w metadanych sklepu obietnic kwot specyficznych dla jednej wersji. Usuń z tytułów i opisów stare liczby oraz informację o podwojeniu.

Pierwszy zakup rozmiaru daje dodatkowe 15% GTP zaokrąglone w górę. Zakup w starej wersji zużywa ten bonus. Nowy klient oznacza profil zakupu w Google Play. Backend rozróżnia warianty na podstawie zweryfikowanego zamówienia. Sufiks `_v2` dotyczy tylko wpisu w zapisie gry. Sprawdź na koncie testowym zakup, jego powtórzenie, synchronizację, zaległą transakcję ze starej wersji i oba rodzaje zwrotów.

**Oddzielnie** dodaj konta do listy testów wewnętrznych aplikacji i do **Ustawienia konta → Testowanie licencji**. Sprawdź konto w oknie płatności i obecność testowej formy płatności. Sam udział w Internal Testing może oznaczać rzeczywiste obciążenia. Przerwij, jeżeli widać prawdziwą kartę. [Testy Billing](https://developer.android.com/google/play/billing/test)

## 3. AdMob i zgoda

- W [AdMob](https://admob.google.com/) wybierz własne konto wydawcy, uzupełnij płatności i zweryfikuj aplikację Android. Powiąż ją z właściwym wpisem Play, gdy będzie dostępny. W informacjach o koncie odczytaj `pub-…`, w ustawieniach aplikacji identyfikator zawierający `~`.
- Dodaj dwie jednostki w tej aplikacji. Pierwsza to **Rewarded**, druga **Interstitial**. Obie mają `/` w identyfikatorze. Baner nie jest używany. Upewnij się, że obie pochodzą z tego samego konta i z tej konkretnej aplikacji. Zgodność prefiksu nie dowodzi własności.
- W **Prywatność i wiadomości** opublikuj odpowiednie formularze UMP dla rynków dystrybucji. Ustaw rzeczywisty adres polityki. Zweryfikuj grupę wiekową i ewentualne wymogi dla dzieci przed uruchomieniem reklam. Ta konfiguracja nie realizuje osobnego trybu dla dzieci.
- W ustawieniach AdMob dodaj każde urządzenie testowe, poczekaj na aktywację i potwierdź oznaczenie reklamy testowej. **Nie klikaj reklam produkcyjnych.** Nie umieszczaj identyfikatorów telefonów w Git. [Urządzenia testowe](https://support.google.com/admob/answer/9691433)
- W witrynie dewelopera podanej na stronie aplikacji opublikuj wpis z własnego panelu AdMob w `/app-ads.txt`. Zachowaj istniejące wpisy innych aplikacji. Sprawdź status w AdMob. [Instrukcja Google](https://support.google.com/admob/answer/9363762)
- Wyłączenie reklam usuwa interstitial po Flush. Reklamy za nagrodę pozostają opcjonalne. Zgoda UMP, załadowanie reklamy i potwierdzenie zdobycia nagrody to osobne warunki. Brak dostępnej reklamy ukrywa akcję.

### Weryfikacja reklamy po spłukaniu

Reklama może pojawić się dopiero po potwierdzeniu wyniku spłukania. Musi być gotowa już w chwili spłukania. Pominięcie animacji, Wstecz, ograniczony ruch, utrata fokusu, zmiana zgody, zmiana reklamy lub przejście w tło anulują próbę. Powrót do gry nie wywołuje emisji. Pierwsza okazja przypada od czwartego spłukania, po 20 minutach gry i 20 minutach sesji. Limit wynosi dwa wyświetlenia na sesję z przerwą co najmniej 10 minut i co najmniej 2 minuty po zdobyciu nagrody z reklamy.

Po utracie callbacku zamknięcia natywna warstwa może odtworzyć zakończenie reklamy, jeśli SDK potwierdziło prezentację, okno gry utraciło i odzyskało fokus, a fokus pozostał stabilny przez sekundę. Pokazanie kolejnej reklamy ani przyznanie nagrody nie wynika z samego wznowienia gry. Jeśli SDK zgłosiło impresję, jest ona rozliczana tylko raz.

Poniższe warianty uruchamiaj w **osobnych, czystych kopiach** repozytorium z [narzędziami Androida i szablonami Godot](BUILD.md). Przygotowanie zmienia pliki eksportu i politykę gry w bieżącej kopii. Nie zatwierdzaj tych plików w Git.

**Test na telefonie** korzysta z przykładowej aplikacji i dwóch [testowych jednostek Google](https://developers.google.com/admob/android/test-ads): Interstitial oraz Rewarded. Pakiet `pl.sundreamsoftware.poopclicker.admobtest` instaluje się obok gry. Działają standardowe limity gry. Zakupy i Analytics pozostają wyłączone. Po zamknięciu interstitial sprawdź dostępność opcjonalnej reklamy Rewarded i jednokrotne przyznanie nagrody.

```bash
python3 tools/play/prepare.py admob-test
tools/godot/export.sh admob-test
adb install -r artifacts/godot/admob-test/PoopClicker.apk
```

**Kontrola własnych identyfikatorów** tworzy niepodpisany AAB do inspekcji. JSON poza repozytorium zawiera wyłącznie trzy ciągi znaków `ADMOB_PUBLISHER_ID`, `ADMOB_APP_ID` i `ADMOB_INTERSTITIAL_ID`. Bez ścieżki narzędzia odczytują te same zmienne środowiskowe. Nie instaluj i nie publikuj tego wariantu.

```bash
export RUNNER_TEMP="$(mktemp -d)"
python3 tools/play/prepare.py admob-check ../PoopClicker-AdMob.json
tools/godot/export.sh aab
tools/play/bundletool.sh
python3 tools/play/verify.py admob-check ../PoopClicker-AdMob.json
```

W pełnym procesie wydania można wczytać te trzy wartości przez `python3 tools/play/configure.py --admob-config ../PoopClicker-AdMob.json`. Pozostałe wartości, w tym odrębna jednostka Rewarded i zatwierdzenie konfiguracji, nadal są wymagane. Tryb bez `--apply` nie zapisuje ustawień na GitHubie.

Dokumentacja Google obejmuje [integrację SDK](https://developers.google.com/admob/android/quick-start?hl=pl), [reklamy pełnoekranowe](https://developers.google.com/admob/android/interstitial?hl=pl), [zgodę UMP](https://developers.google.com/admob/android/privacy?hl=pl) i [zasady umieszczania reklam](https://support.google.com/admob/answer/6128543?hl=pl).

## 4. Firebase i zabezpieczenie żądań

1. W [Firebase Console](https://console.firebase.google.com/) wybierz własny projekt, zarejestruj aplikację Android o identycznym pakiecie. Dodaj SHA-256 certyfikatu **podpisywania aplikacji przez Play**. Dla ograniczenia klucza Android użyj też SHA-1 właściwego certyfikatu. Skonfiguruj Google Analytics i retencję. Włączone przez użytkownika zdarzenia mają prefiks `pc_`. Zgoda na Analytics jest osobną opcją.
2. Połącz projekt Google Cloud z Play Integrity w Play Console. W Firebase **App Check → Apps** zarejestruj aplikację u dostawcy Play Integrity. Użyj właściwego projektu, certyfikatu i reguł rozpoznawania aplikacji z Play. Backend sprawdza token App Check oraz dokładny identyfikator aplikacji Firebase. Nie używaj dostawcy debug ani tokenów debugowania. [App Check](https://firebase.google.com/docs/app-check/android/play-integrity-provider)
3. Pobierz **plik konfiguracji aplikacji Android** `google-services.json`. Przechowuj go poza repo. Plik JSON klucza prywatnego konta usługi jest innym dokumentem. Nie twórz i nie przekazuj kluczy kont usług.
4. W Google Cloud ogranicz klucz klienta Firebase do odpowiednich usług i aplikacji Android. Sprawdź działanie App Check po ograniczeniu. Identyfikatory AdMob, adresy URL i konfiguracja kliencka Firebase są możliwe do odczytania z aplikacji. Nie mogą służyć jako hasło. [Ograniczenia kluczy Firebase](https://firebase.google.com/docs/projects/api-keys)

## 5. Serwer weryfikacji i zwrotów

Wybrana architektura wykorzystuje Cloud Run i Firestore w projekcie Firebase. Wymaga rozliczeń Google Cloud. Skonfiguruj alerty kosztowe, limity instancji i zasady retencji. Obsługę backendu zawiera [server/play](server/play). Nie wysyłaj całego repo jako kontekstu budowania.

| Tożsamość | Dostęp |
|---|---|
| Publisher używany przez GitHub OIDC | Play Console → użytkownicy i uprawnienia → wyłącznie Poop Clicker. Odczyt aplikacji i wydawanie do ścieżek testowych. Bez publikacji produkcyjnej i zarządzania finansami |
| `PLAY_RECEIPT_ACCOUNT` | Osobne konto usługi do rozliczeń. Tylko ta aplikacja, uprawnienia Play do odczytu danych finansowych, zamówień i zarządzania zamówieniami zgodnie z [wymaganiami Billing API](https://developers.google.com/android-publisher/getting_started). Bez wydawania aplikacji |
| Konto uruchomieniowe Cloud Run | Dostęp do dedykowanej bazy Firestore, np. `roles/datastore.user`. Prawo uzyskiwania tokenu wyłącznie konta rozliczeń, np. `roles/iam.serviceAccountTokenCreator` nad `PLAY_RECEIPT_ACCOUNT` |
| Konto harmonogramu | `roles/run.invoker` tylko na zadaniu zwrotów |

1. Włącz API Google Play Android Developer, IAM Service Account Credentials, Cloud Build, Artifact Registry, Cloud Run, Cloud Scheduler, Firebase App Check i Firestore. Załóż domyślną bazę Firestore w trybie Native. Zablokuj aplikacji mobilnej bezpośredni zapis i odczyt kolekcji `poopclicker_play_v1` i `poopclicker_jobs`. SDK serwera używa IAM. Sprawdź, czy szersza reguła nie nadaje dostępu. [Reguły Firestore](https://firebase.google.com/docs/firestore/security/get-started)
2. Zbuduj obraz z katalogu `server/play`, wdróż usługę i zadanie z tego samego obrazu. Poniższe polecenia Bash zakładają wybrany projekt, własny region, istniejące repozytorium Artifact Registry oraz jawnie ustawione zmienne powłoki. `IMAGE` jest pełną ścieżką obrazu z unikalnym tagiem. `FIREBASE_APP_ID` to identyfikator Android z ustawień Firebase, `RUNTIME_SA` i `PLAY_RECEIPT_ACCOUNT` to adresy odpowiednich kont usług.

```bash
set -eu
gcloud builds submit server/play --tag "$IMAGE"
gcloud run jobs deploy poopclicker-refunds --image "$IMAGE" --region "$REGION" \
  --service-account "$RUNTIME_SA" --command python --args app.py,refunds \
  --set-env-vars "PLAY_RECEIPT_ACCOUNT=$PLAY_RECEIPT_ACCOUNT" --tasks 1 --max-retries 2
gcloud run jobs execute poopclicker-refunds --region "$REGION" --wait
gcloud run deploy poopclicker-orders --image "$IMAGE" --region "$REGION" \
  --service-account "$RUNTIME_SA" --allow-unauthenticated --max-instances 3 --concurrency 2 \
  --set-env-vars "FIREBASE_APP_ID=$FIREBASE_APP_ID,PLAY_RECEIPT_ACCOUNT=$PLAY_RECEIPT_ACCOUNT"
```

3. Usługa jest osiągalna przez HTTPS. Publiczny `GET /health` sprawdza ostatnie wykonanie zadania, pozostałe endpointy przyjmują żądania POST z App Check. Test bez tokenu musi zwrócić 403. W Cloud Run Jobs dodaj wyzwalacz Scheduler na koncie harmonogramu, np. `0 * * * *` w UTC. Alarmuj po dwóch nieudanych wykonaniach. Starszy niż 24 godziny wynik blokuje kolejne wydanie. Play udostępnia ograniczone okno historii unieważnień. Długa przerwa wymaga ręcznego uzgodnienia.
4. Zapisz publiczny adres HTTPS usługi jako `BILLING_URL`, bez ścieżki i ukośnika na końcu. Obsługiwany jest adres `run.app` lub subdomena `sundreamsoftware.pl`. Nie włączaj logowania treści, nagłówków ani pełnych wychodzących URL API Play, które zawierają tokeny zakupów. Zabezpiecz logi infrastruktury i ustaw czas ich przechowywania.
5. Sprawdź wstępnie `/health`. Wykonanie zadania potwierdza odczyt anulowań. Dostarczenie i rozliczenie produktu wymaga oddzielnej transakcji testowej.

## 6. GitHub i tożsamość wydawcy

W [Settings → Environments](https://github.com/SundreamSoftware/PoopClicker/settings/environments) utwórz `play-internal`. Dodaj **Required reviewers** i ustaw **Selected branches and tags** z jedną regułą typu branch o nazwie `master`. Nie dodawaj tagów. Ogranicz możliwość ominięcia ochrony i chroń zmiany workflow przez przegląd PR. Workflow sprawdza konfigurację przez API. Zmiany w PR nie mają dostępu do nowych sekretów. Nigdy nie twórz ich kopii na poziomie repozytorium lub organizacji.

W **Google Cloud → IAM i administracja → Workload Identity Federation** sprawdź dostawcę GitHub OIDC. Zalecany jest osobny provider z issuerem `https://token.actions.githubusercontent.com`. Mapuj `google.subject=assertion.sub` i `attribute.repository_id=assertion.repository_id`. Ogranicz powiązanie `roles/iam.workloadIdentityUser` do właściwego principalSet repo na koncie publishera. Nie nadawaj go całej puli. Przykładowy warunek dla tego repozytorium po weryfikacji jego ID i ID organizacji:

```text
assertion.repository_id == '1327158441' &&
assertion.repository_owner_id == '126334242' &&
assertion.ref == 'refs/heads/master' &&
assertion.environment == 'play-internal' &&
assertion.event_name == 'workflow_dispatch' &&
assertion.workflow_ref == 'SundreamSoftware/PoopClicker/.github/workflows/google-play-internal.yml@refs/heads/master'
```

[Instrukcja WIF](https://cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines). Wprowadź ograniczenie w Google Cloud. Warunek zapisany w tym pliku nie zmienia uprawnień. Zweryfikuj stare powiązania i usuń zbędne dostępy po migracji.

### Environment secrets

| Nazwa | Wartość |
|---|---|
| `PLAY_UPLOAD_STORE_B64` | Base64 oryginalnego keystore przesyłania, bez podziału wierszy |
| `PLAY_UPLOAD_ALIAS` | Alias właściwego klucza |
| `PLAY_UPLOAD_STORE_PASSWORD` | Hasło keystore |
| `PLAY_UPLOAD_KEY_PASSWORD` | Hasło klucza |
| `PLAY_ADMOB_APP_ID` | AdMob → ustawienia aplikacji, ID z `~` |
| `PLAY_ADMOB_REWARDED_ID` | Jednostka Rewarded, ID z `/` |
| `PLAY_ADMOB_INTERSTITIAL_ID` | Jednostka Interstitial, ID z `/` |
| `PLAY_FIREBASE_ANDROID_B64` | Base64 aplikacyjnego `google-services.json`, bez podziału wierszy |

### Environment variables

| Nazwa | Wartość |
|---|---|
| `PLAY_VERSION_FLOOR` | Najwyższy wcześniejszy kod wersji z Play Console |
| `UPLOAD_CERT_SHA256` | SHA-256 certyfikatu przesyłania, 64 znaki hex bez dwukropków |
| `WIF_PROVIDER` | Pełna nazwa dostawcy `projects/…/locations/global/workloadIdentityPools/…/providers/…` z numerem projektu |
| `PLAY_ACCOUNT` | E-mail konta usługi wydawcy |
| `ADMOB_PUBLISHER_ID` | ID własnego wydawcy `pub-…` |
| `FIREBASE_PROJECT_ID` | Tekstowe ID projektu Firebase |
| `BILLING_URL` | Adres z punktu 5 |
| `PRIVACY_URL` | Bezpośredni adres HTTPS publicznego dokumentu w domenie sundreamsoftware.pl, bez przekierowania |
| `PRIVACY_SHA256` | SHA-256 dokładnych bajtów publicznej strony HTML |
| `PLAY_CONFIG_SHA256` | Skrót zatwierdzonego zestawu identyfikatorów i adresów z narzędzia poniżej |

### Wprowadzenie danych z komputera

Po przeglądzie kodu, w zaufanej lokalnej kopii repo, uruchom `python tools/play/configure.py`. Tryb domyślny sprawdza dane i wyświetla skrót oraz końcówki identyfikatorów. Nie wysyła nic do GitHub. Porównaj je z własnymi konsolami. Skrót wykrywa zamiany po zatwierdzeniu, ale nie potwierdza praw własności konta.

Do zapisania danych można użyć panelu GitHub albo `python tools/play/configure.py --apply` z Pythonem 3.11+, JDK 17 i zalogowanym GitHub CLI. Ten wariant sprawdza certyfikat, pyta o potwierdzenie nazwy środowiska i nadpisuje wskazane ustawienia przez `gh`. Sekrety trafiają na standardowe wejście procesu. Narzędzie koduje pliki do Base64 lokalnie. Błąd w trakcie zapisu może zostawić niepełny zestaw, więc sprawdź wszystkie nazwy. Nie wklejaj wartości do czatu, PR, Issues, argumentów poleceń, logów ani pól workflow_dispatch.

## 7. Polityka i formularze Play

Przed dopuszczeniem tej wersji do sprzedaży sprawdź również następujące punkty.

- [Płatności i losowe przedmioty](https://support.google.com/googleplay/android-developer/answer/9858738?hl=en). W nowym skarbcu gracz widzi konkretne przedmioty. Dla odziedziczonych skrzyń sprawdź widoczność szans także na drodze prowadzącej do zakupu klucza. Zachowaj informację przed transakcją, przy samej ofercie.
- [Zasady programu dla rodzin](https://support.google.com/googleplay/android-developer/answer/9893335?hl=en). Ustal faktyczną grupę odbiorców. Gdy obejmuje dzieci, zweryfikuj dobór SDK i ich konfigurację, formaty reklam oraz zasady przetwarzania danych przed włączeniem emisji.
- [Bezpieczeństwo danych](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en). Zweryfikuj zdarzenia Analytics po zgodzie oraz po jej wycofaniu. Wersja 1.4 dodaje czas rundy i FP, kontrakty, zakupy generatorów, przepływy GTP, Przebicie, powrót offline i wynik reklamy. W panelu analitycznym monitoruj medianę salda aktywnych graczy. Próg do oceny wynosi 2000 GTP. Sam klient nie tworzy alarmu w chmurze. [Procedura testu retencji](docs/RETENTION_PL.md) opisuje nowe zdarzenia, lokalny raport i flagę progu 2000 GTP.

Uruchom `python tools/play/privacy.py`. Uzupełnij potwierdzone dane administratora, publiczny kontakt, odbiorców, okresy przechowywania danych i logów oraz zasady ewentualnych transferów poza EOG w obu językach. Sprawdź [szablon](tools/play/privacy.html) pod kątem faktycznej konfiguracji i podstaw prawnych. Opublikuj wygenerowany `artifacts/privacy/index.html` jako statyczny HTML bez logowania, np. pod własną ścieżką w sundreamsoftware.pl. Nie publikuj surowego szablonu. Skontroluj końcową treść i SHA-256 po ewentualnej minifikacji. Kod porównuje pobraną stronę z zatwierdzonym skrótem. Ten sam URL wstaw do Play Console i UMP. Gra pokazuje go w ustawieniach wydania sklepowego.

W **Zasady → Zawartość aplikacji** uzupełnij deklarację reklam, identyfikator reklamowy, odbiorców, dostęp, klasyfikację IARC i zakupy w aplikacji. Sprawdź zasady dotyczące płatnej zawartości losowej, jeśli zakupiona waluta daje do niej dostęp. Przed przejściem poza wyłączne testy wewnętrzne uzupełnij Data safety. Nie zaznaczaj z góry braku zbierania danych.

| Obszar | Co sprawdzić w konfiguracji i ruchu sieciowym |
|---|---|
| AdMob / UMP | Przybliżona lokalizacja z IP, interakcje, diagnostyka, identyfikatory urządzenia i reklamy, odbiorcy i zgody |
| Firebase Analytics | Aktywność, sesje, zdarzenia zakupu, identyfikatory instancji, retencja i wycofanie zgody |
| Play i serwer | Historia zakupów, identyfikator instalacji, token przejściowy i jego skrót, zapobieganie oszustwom, retencja i sposób obsługi żądań usunięcia |
| App Check, Play Integrity i Cloud Run | Dane integralności, IP i metadane żądań w logach infrastruktury |
| Zapis | Kopia Android i eksport inicjowany przez użytkownika. Zweryfikuj zakres rzeczywiście wysyłanych danych |

Źródła do formularza obejmują [Google Play](https://support.google.com/googleplay/android-developer/answer/10787469), [AdMob](https://developers.google.com/admob/android/privacy/play-data-disclosure), [Firebase](https://firebase.google.com/docs/android/play-data-disclosure) i [RODO, art. 13](https://eur-lex.europa.eu/eli/reg/2016/679/oj?locale=pl). Ostateczne deklaracje zależą od ustawień kont i rzeczywistego przetwarzania.

## 8. Uruchomienie i odbiór

1. Po scaleniu i pozytywnych testach przejdź do **Actions → Godot Play Internal → Run workflow → master**. Zaznacz zgodę na publikację wewnętrzną. Osoba zatwierdzająca sprawdza SHA, ustawienia kont, testowe urządzenia oraz zabezpieczenie zapisów.
2. Proces wylicza kod większy od widocznych wersji i dolnej granicy, sprawdza paczkę i certyfikat, następnie ponownie weryfikuje wersje w Play. Używa wyłącznie `internal`. Nie archiwizuje podpisanego AAB w publicznym GitHub. Nie modyfikuj wydania w Play Console podczas trwania operacji. Po przerwaniu sprawdź historię wersji przed kolejną próbą.
3. Zweryfikuj numer wersji i listę testerów w Play Console. Testuj instalację przez Play. Przejdź przez [listę odbioru](docs/RELEASE_CHECKLIST.md). W razie problemu wstrzymaj dystrybucję i wydaj poprawkę z wyższym kodem. Zachowaj eksport zapisu. Nie używaj debug APK jako aktualizacji wersji sklepowej.
