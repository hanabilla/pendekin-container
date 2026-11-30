# Screenshot Dokumentasi: Pendekin (Container Engineer)

Screenshot berikut diambil oleh **Hanabilla** di laptop Windows (PowerShell 5.1, Docker Desktop) setelah repo kelompok di-clone dari nol. Urutannya mengikuti alur kerja Container Engineer: **persiapan → build image → menjalankan stack → uji aplikasi dan tantangan K01 → uji keamanan dan keandalan**.

Stack Pendekin terdiri dari tiga service: **app** (Laravel 13, PHP 8.3), **db** (MySQL 8.4), dan **redis** (Redis 7, tantangan K01).

## Ringkasan

| No | Screenshot | Yang dibuktikan |
|---|---|---|
| 01 | Setup dan clone | Identitas Git, format baris Linux, kode dari branch PR #9 |
| 02 | `.env` dan build test | `.env` dibuat dan diabaikan Git, build stage test |
| 03 | Cek `.env` | Compose memakai image hasil build lokal |
| 04 | Build runtime | Image produksi dari 5 stage |
| 05 | Compose up + migrasi otomatis | 3 service healthy, entrypoint menjalankan migrate + seed |
| 06 | `/health` 200 dan `/demo01` 302 | Aplikasi sehat, redirect sesuai tantangan K01 |
| 07 | Cache Redis | Redirect disimpan di Redis (tantangan K01) |
| 08 | Isolasi network | Network internal tanpa akses internet |
| 09 | Non-root dan `/health` 503 | App berjalan sebagai `www-data`, kegagalan DB terdeteksi |
| 10 | `/health` pulih | Aplikasi pulih otomatis |
| 11 | Persistensi | Data selamat, migrasi tidak diulang |

---

## A. Persiapan

### 01. Konfigurasi Git dan clone repo kelompok
![01 setup dan clone](01-setup-clone.png)

```powershell
git config --global user.name "Hanabilla"
git config --global user.email "..."
git config --global core.autocrlf input
git clone https://github.com/danil020/pendekin.git
git checkout container/auto-migrate
git log --oneline -3
```
`core.autocrlf input` penting di Windows. Opsi ini menjaga file seperti `docker/entrypoint.sh` tetap memakai format baris Linux (LF). Kalau tersimpan sebagai CRLF, container akan gagal start dengan error `not found`.

`git log` menampilkan dua commit Hanabilla di atas `main`: `d8e0a5f` (ganti `ADD --chmod` agar bisa build tanpa BuildKit) dan `5a068e6` (entrypoint migrasi otomatis). Keduanya kemudian di-merge ke `main` lewat **PR #9**.

### 02. Membuat `.env` dan build stage test
![02 env dan build test](02-env-dan-build-test.png)

```powershell
Copy-Item .env.example .env
# APP_KEY dibuat dengan generator acak bawaan Windows (hasilnya disensor)
Get-ChildItem -Force .env*
git check-ignore -v .env
docker compose config -q
docker build --target test -t pendekin:test .
```
- **APP_KEY** dibuat langsung di PowerShell dengan `RandomNumberGenerator` (32 byte acak, format `base64:`), tanpa perlu PHP di laptop. Nilainya disensor di gambar karena ini rahasia untuk enkripsi session dan cookie.
- `Get-ChildItem` memastikan file bernama `.env`, bukan `.env.txt`.
- `.gitignore:3:.env` membuktikan `.env` diabaikan Git, jadi password database dan APP_KEY tidak mungkin ikut ter-commit.
- `docker compose config -q` tanpa output berarti `compose.yaml` valid dan semua variabel wajib (`DB_PASSWORD`, `DB_ROOT_PASSWORD`) sudah terisi.

Build stage `test` pertama memakan waktu lama (656 detik) karena harus mengunduh image PHP dan Composer, lalu mengompilasi ekstensi PHP (`pdo_mysql`, `pdo_sqlite`, `pcntl`, `bcmath`, `zip`) dari source. Build berikutnya jauh lebih cepat karena memakai cache.

### 03. Cek konfigurasi `.env`
![03 cek env](03-cek-env-image-tag.png)

```powershell
Select-String "IMAGE_TAG|APP_PORT" .env
docker build --progress=plain --target test -t pendekin:test .
```
`IMAGE_TAG=local` membuat compose menjalankan `nielldd/pendekin-app:local`, yaitu image hasil build di laptop ini, bukan tag `latest` di Docker Hub yang dibuat sebelum PR #9 masuk. `APP_PORT=8000` menentukan port aplikasi di host. Opsi `--progress=plain` menampilkan log build lengkap per langkah dan dipakai untuk melacak error saat build pertama gagal.

---

## B. Build image

### 04. Build image produksi (stage runtime)
![04 build runtime](04-build-runtime.png)

```powershell
docker build --target runtime -t nielldd/pendekin-app:local .
```
Build selesai `FINISHED` (30/30 langkah, 34 detik). Dockerfile memakai **5 stage**:

| Stage | Isi |
|---|---|
| `php-base` | PHP 8.3 alpine, ekstensi PHP, Composer |
| `test` | Dependency lengkap, menjalankan `php artisan test` |
| `vendor-prod` | `composer install --no-dev` (tanpa paket development) |
| `assets` | Node 22 hanya untuk `npm run build` (Vite + Tailwind) |
| `runtime` | php-base + vendor produksi + hasil build aset, user `www-data` |

Node.js hanya dipakai saat build. Image runtime tidak membawa Node maupun `node_modules`, hanya file `public/build` hasilnya. Langkah `CACHED [php-base ...]` menunjukkan ekstensi PHP yang sudah dikompilasi di stage test dipakai ulang, tidak dikompilasi lagi.

---

## C. Menjalankan stack

### 05. Compose up dan migrasi otomatis lewat entrypoint
![05 compose up auto migrate](05-compose-up-auto-migrate.png)

```powershell
docker compose down -v
docker compose up -d --wait
docker compose logs app
```
`down -v` menghapus volume database agar pengujian dimulai dari **database kosong**, seperti deploy pertama di server baru. `up --wait` membuat network `public` dan `internal` serta volume `db_data`. **db** dan **redis** dinyatakan Healthy lebih dulu (11.7 detik), baru **app** (16.6 detik). Urutan ini diatur oleh `depends_on: condition: service_healthy` untuk db dan redis.

Log app menunjukkan hasil kerja **PR #9 Hanabilla**: `docker/entrypoint.sh` otomatis menjalankan `php artisan migrate --force` (enam tabel dibuat, termasuk `links` dan `link_daily_stats`), lalu `php artisan db:seed --force`, sebelum server start. Sebelum perbaikan ini, deploy di database kosong membuat `/demo01` membalas **500** karena tabel belum ada, dan Smoke Test tantangan K01 pasti gagal.

### 06. `/health` 200 dan `/demo01` 302
![06 health dan redirect 302](06-health-dan-redirect-302.png)

```powershell
curl.exe -i http://localhost:8000/health
curl.exe -i http://localhost:8000/demo01
```
- `/health` membalas `200 OK` dengan `{"status":"ok","database":"connected","cache":"connected"}`. Endpoint ini mengecek **MySQL dan Redis** sekaligus, dan dipakai oleh `HEALTHCHECK` di Dockerfile serta Smoke Test Jenkins.
- `/demo01` membalas **`302 Found`** dengan `Location: https://example.com/demo`. Kode `demo01` berasal dari seeder, sehingga selalu ada setelah deploy. **Tantangan K01** mensyaratkan Smoke Test memeriksa bahwa kode contoh membalas 302.

Header `X-Powered-By: PHP/8.3.37` menunjukkan aplikasi berjalan di PHP 8.3 dari image. Cookie `XSRF-TOKEN` dan `pendekin-session` adalah session lokal yang berlaku 2 jam, bukan rahasia aplikasi.

---

## D. Tantangan K01, keamanan, dan keandalan

### 07. Cache redirect di Redis (tantangan K01)
![07 redis cache](07-redis-cache.png)

```powershell
docker compose exec redis redis-cli -n 1 FLUSHDB
curl.exe -s -o NUL http://localhost:8000/demo01
docker compose exec redis redis-cli -n 1 --scan
```
Cache Redis dikosongkan dulu (`OK`), lalu `/demo01` diakses sekali. Setelah itu muncul key **`pendekin-database-pendekin-cache-link:demo01`**. Artinya data link disimpan di Redis, sehingga redirect berikutnya tidak perlu query ke MySQL. **Tantangan K01** meminta Redis sebagai service ketiga yang hanya ada di network internal: Redis tidak punya port ke host, jadi hanya bisa diakses lewat `docker compose exec` atau dari app.

### 08. Isolasi network internal
![08 isolasi network](08-isolasi-network.png)

```powershell
docker network inspect pendekin_internal --format "{{.Internal}}"
docker run --rm --network pendekin_internal alpine ping -c1 -W2 8.8.8.8
```
Network `internal` bernilai `true`, sesuai `internal: true` di `compose.yaml`. Container uji di network itu tidak bisa menjangkau internet (`ping: sendto: Network unreachable`). **db** dan **redis** hanya terhubung ke network ini, jadi keduanya tidak bisa diakses dari luar dan tidak bisa menghubungi luar. Hanya **app** yang terhubung ke dua network (`public` dan `internal`) dan membuka port 8000.

### 09. User non-root dan `/health` 503 saat DB mati
![09 non-root dan health 503](09-non-root-dan-health-503.png)

```powershell
docker compose exec app whoami
docker compose stop db
curl.exe -i http://localhost:8000/health
```
- App berjalan sebagai **`www-data`**, bukan root (instruksi `USER www-data` di Dockerfile). Hanya folder `storage` dan `bootstrap/cache` yang bisa ditulis oleh user ini.
- Saat database dihentikan, `/health` membalas **`503 Service Unavailable`** dengan `"database":"disconnected"`, sedangkan `"cache":"connected"` tetap. Ini menunjukkan health check memeriksa tiap dependency secara terpisah. Kode 503 membuat `curl -f` di Smoke Test Jenkins gagal, sehingga deploy yang rusak terdeteksi.

### 10. Database dinyalakan lagi: pulih otomatis
![10 health pulih](10-health-pulih.png)

```powershell
docker compose start db
Start-Sleep 20
curl.exe -i http://localhost:8000/health
```
Setelah database start dan menunggu 20 detik (waktu MySQL siap), `/health` kembali **`200 OK`** dengan database dan cache `connected`, tanpa me-restart app. Ditambah `restart: unless-stopped` di ketiga service, stack bisa pulih sendiri dari gangguan sementara.

### 11. Persistensi data dan migrasi idempoten
![11 persistensi](11-persistensi.png)

```powershell
docker compose down
docker compose up -d --wait
"SELECT code, original_url FROM links;" | docker compose exec -T db sh -c 'mysql -upendekin -p$MYSQL_PASSWORD pendekin'
docker compose logs app | Select-String "Nothing to migrate"
```
`down` menghapus ketiga container dan kedua network, tapi **tanpa `-v`**, sehingga volume `db_data` tetap ada. Setelah `up`, tabel `links` masih berisi keempat link dari seeder (`demo01`, `portfolio`, `nonaktif`, `kedaluwarsa`). Password database diambil dari variabel di dalam container, jadi tidak tampil di layar.

Log `Nothing to migrate.` menunjukkan entrypoint aman dijalankan berulang kali (**idempoten**). Migrasi yang sudah pernah dijalankan dilewati, dan data yang ada tidak tersentuh. Karena itu entrypoint bisa berjalan di setiap restart dan setiap deploy pipeline tanpa risiko.
