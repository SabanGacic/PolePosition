# PolePosition

Platforma za rezervaciju termina na kart-stazi i praćenje rezultata vožnje.
Sistem čine REST API (.NET 9), Worker servis (RabbitMQ + SMTP), desktop aplikacija (Flutter, Windows) i mobilna aplikacija (Flutter, Android).

## Preduslovi

- Docker Desktop
- Flutter SDK (zadnja stabilna verzija)
- Android emulator (AVD) za mobilnu aplikaciju
- 7-Zip ili drugi alat za otpakivanje ZIP arhive sa šifrom

## Pokretanje

1. Raspakuj `.env-tajne.zip` u glavni folder projekta (šifra: `fit`). Dobijaš fajl `.env`.
2. Iz glavnog foldera pokreni:

```
docker compose up -d --build
```

Ovim se podižu SQL Server, RabbitMQ, API, Worker i Stripe CLI. Migracije i test podaci se primjenjuju automatski pri pokretanju API-ja.

3. API je dostupan na `http://localhost:5000` (Swagger: `http://localhost:5000/swagger`), a RabbitMQ konzola na `http://localhost:15672`.

### Desktop aplikacija (Windows)

```
cd poleposition_desktop
flutter pub get
flutter run -d windows --dart-define=API_BASE_URL=http://localhost:5000
```

Gotova release verzija je u `PolePosition-desktop.zip`: raspakuj arhivu i pokreni `poleposition_desktop.exe`.

### Mobilna aplikacija (Android emulator)

```
cd poleposition_mobile
flutter pub get
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:5000
```

Gotov release APK je `PolePosition-mobile.apk`. Instalira se na emulator s `adb install -r PolePosition-mobile.apk`.

## Test korisnici

| Aplikacija | Email | Lozinka | Uloga |
| --- | --- | --- | --- |
| Desktop | desktop@poleposition.ba | Test1234 | Admin |
| Mobilna | mobile@poleposition.ba | Test1234 | Driver |
| Više uloga | instruktor@poleposition.ba | Test1234 | Instructor |

Dodatni vozači s test rezultatima: `brzi@poleposition.ba`, `srednji@poleposition.ba`, `ostali@poleposition.ba` (lozinka `Test1234`).

## Plaćanje (Stripe sandbox)

Testna kartica: `4242 4242 4242 4242`, bilo koji budući datum isteka i bilo koji CVC. Potvrda plaćanja stiže na server preko Stripe webhooka (kontejner `stripe-cli`).

## Preporuke

Opis sistema preporuka nalazi se u fajlu `recommender-dokumentacija.md`.

## Build

```
flutter clean
flutter build apk --release --dart-define=API_BASE_URL=http://10.0.2.2:5000
flutter build windows --release --dart-define=API_BASE_URL=http://localhost:5000
```

- APK: `poleposition_mobile/build/app/outputs/flutter-apk/app-release.apk`
- Windows: `poleposition_desktop/build/windows/x64/runner/Release`