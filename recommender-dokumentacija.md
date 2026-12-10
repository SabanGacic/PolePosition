# Sistem preporuka

Sistem preporučuje korisniku tip sesije (Obuka, Trka ili Slobodna vožnja) za odabranu stazu. Implementiran je u `RecommendationService` i dostupan preko `RecommendationsController`.

## Ulaz i izlaz

- **Ulaz:** identifikator korisnika (iz tokena) i `trackId` staze.
- **Izlaz:** lista od najviše dvije preporuke (`RecommendationDto`) sa poljima `SessionTypeId`, `SessionTypeName`, `Source` (`ContentBased` ili `PopularityBased`) i `Reason` (tekstualno objašnjenje na bosanskom).
- Ako staza ne postoji, vraća se greška "Staza nije pronađena".

## Algoritam 1: preporuka na osnovu vještine (content-based)

Poredi korisnikov prosječni krug sa ostalim vozačima na istoj stazi.

1. Dohvate se svi rezultati krugova (`LapResults`) na odabranoj stazi i grupišu po vozaču. Za svakog se računa prosječno vrijeme kruga u sekundama i broj krugova.
2. Preporuka se ne daje ako korisnik ima manje od 2 kruga (`MinSessionsForSkill = 2`) ili ako na stazi nema drugih vozača.
3. Računa se udio ostalih vozača koji su sporiji od korisnika (`slowerThanMe`).
4. Tip sesije se bira prema pragovima:

| Udio sporijih vozača | Preporuka |
| --- | --- |
| manje od 0,33 | Obuka (s instruktorom) |
| od 0,33 do 0,66 | Slobodna vožnja |
| 0,66 ili više | Trka |

Obrazloženje (`Reason`) navodi korisnikov prosjek kruga, položaj u odnosu na ostale vozače i naziv staze. Ako traženi tip ne postoji u šifrarniku (`SessionTypes`), baca se `BusinessException`.

## Algoritam 2: preporuka po popularnosti

Preporučuje tip sesije s najviše rezervacija na odabranoj stazi u zadnjih 90 dana (`PopularityDays = 90`).

- Uzimaju se rezervacije koje nisu otkazane, za sesije na toj stazi, kreirane unutar perioda.
- Grupišu se po tipu sesije i bira se tip s najvećim brojem.
- Ako nema rezervacija u periodu, ova preporuka se ne daje.
- Ako je isti tip već preporučen prvim algoritmom, ne ponavlja se.

Ovaj algoritam rješava problem hladnog starta: novi korisnik bez dovoljno krugova i dalje dobija smislenu preporuku.

## Evidencija preporuka

Svaka vraćena preporuka se upisuje u tabelu `RecommendationLogs` (korisnik, preporučeni tip sesije, razlog). To omogućava kasniju analizu i poboljšanje pragova.

## Ograničenja

- Razmatraju se samo tipovi Obuka, Trka i Slobodna vožnja.
- Preporuke su po stazi, pa vještina na jednoj stazi ne prenosi se na drugu.
- Pragovi (0,33 i 0,66) i period popularnosti su konstante u kodu.