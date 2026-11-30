# Pendekin: Dokumentasi Container Engineer

Dokumentasi kerja **Container Engineer** untuk Tugas Besar 1 DevOps (CI/CD Pipeline Jenkins), studi kasus **K01 Pendekin** (URL shortener).

| | |
|---|---|
| Nama | Hanabilla |
| Peran | Container Engineer |
| Repo kelompok | https://github.com/danil020/pendekin |
| Kontribusi container | PR #4 `feat/minggu1-container` (Dockerfile, compose.yaml, .dockerignore) dan branch `container/auto-migrate` (entrypoint migrasi otomatis) |
| Image | `nielldd/pendekin-app` (Docker Hub) |
| Stack | Laravel 13 (PHP 8.3) + MySQL 8.4 + Redis 7, Docker Compose |

Repo ini menyimpan salinan file container, penjelasan desainnya, dan **output asli** dari setiap pengujian (folder [`bukti/`](bukti)). Kode aplikasi tetap berada di repo kelompok.

---

## 1. Tanggung jawab Container Engineer

Menurut panduan tugas, tanggung jawabnya adalah **Dockerfile, compose.yaml, .env.example, dan healthcheck**. Buktinya di laporan berupa isi file dan output `docker compose ps`. Komponen nilai terkait: **Containerization 15%**. Selain itu, ada juga bagian container dari **tantangan DevOps K01**:

> Tambahkan **service ketiga Redis** sebagai cache redirect URL (Redis juga hanya di network internal). Stage Smoke Test wajib memeriksa bahwa satu kode contoh menghasilkan status **302**.

### Checklist ketentuan B (Container) + tantangan K01

| Ketentuan | Status | Bukti |
|---|---|---|
| Dockerfile ditulis sendiri, multi-stage, ada stage `test` | ✅ 5 stage | [`01`](bukti/01-stage-test.txt), [`02`](bukti/02-build-runtime.txt) |
| compose.yaml minimal 2 service | ✅ 3 service: `app`, `db`, `redis` | [`03`](bukti/03-deploy-baru-auto-migrate.txt) |
| Network backend `internal: true` | ✅ `internal` | [`06`](bukti/06-isolasi-network-dan-user.txt) |
| Volume untuk data database | ✅ `db_data` | [`08`](bukti/08-persistensi-dan-restart.txt) |
| Healthcheck pada database | ✅ (juga pada redis dan app) | [`03`](bukti/03-deploy-baru-auto-migrate.txt) |
| `depends_on` dengan `condition: service_healthy` | ✅ app menunggu db **dan** redis | `compose.yaml` |
| `restart: unless-stopped` | ✅ ketiga service | [`08`](bukti/08-persistensi-dan-restart.txt) |
| Image dari Docker Hub (`image:`, bukan `build:`) | ✅ `nielldd/pendekin-app:${IMAGE_TAG}` | `compose.yaml` |
| Rahasia di `.env`, `.env` di `.gitignore`, ada `.env.example` | ✅ | [`09`](bukti/09-git-env-aman-dan-commit.txt) |
| **K01:** Redis sebagai service ketiga, hanya di network internal | ✅ | [`05`](bukti/05-redis-cache-redirect.txt), [`06`](bukti/06-isolasi-network-dan-user.txt) |
| **K01:** kode contoh `demo01` menghasilkan **302** | ✅ langsung setelah deploy | [`04`](bukti/04-health-dan-redirect-302.txt) |

---

## 2. Arsitektur container

```mermaid
flowchart LR
    user([Browser / curl / Jenkins Smoke Test]) -- "port APP_PORT → 8000" --> app
    subgraph pub["network: public"]
      app["app<br/>nielldd/pendekin-app<br/>PHP 8.3, user www-data"]
    end
    subgraph int["network: internal (internal: true)"]
      db[("db<br/>mysql:8.4")]
      redis[("redis<br/>redis:7-alpine<br/>cache redirect")]
    end
    app -- "3306" --> db
    app -- "6379" --> redis
    db --- vol[("volume: db_data")]
```

- **app** ikut dua network. Lewat `public`, port aplikasi terbuka ke host. Lewat `internal`, app bisa menghubungi db dan redis.
- **db** dan **redis** hanya ada di `internal`. Network ini `internal: true`, jadi keduanya tidak membuka port ke host dan tidak punya akses internet.
- Alur redirect `GET /{kode}`: app mengecek Redis dulu (`link:{kode}`, TTL 1 jam). Kalau belum ada, app membaca MySQL lalu menyimpannya ke Redis, kemudian membalas **302** ke URL asli. Link yang nonaktif atau kedaluwarsa dibalas **410**.

---

## 3. Daftar pekerjaan (step + penjelasan)

### Step 1: Dockerfile multi-stage (5 stage)
File: [`container/Dockerfile`](container/Dockerfile)

| Stage | Isi | Alasan |
|---|---|---|
| `php-base` | `php:8.3-cli-alpine` + ekstensi `pdo_mysql`, `pdo_sqlite`, `pcntl`, `bcmath`, `zip` + Composer | Fondasi bersama untuk semua stage PHP, supaya ekstensi cukup dipasang sekali |
| `test` | `composer install` (termasuk dev), `.env` dari contoh, `key:generate`, lalu `CMD php artisan test` | Jenkins cukup menjalankan `docker build --target test` lalu `docker run --rm`. Mesin Jenkins tidak perlu PHP. Test memakai SQLite in-memory (`phpunit.xml`), jadi tidak butuh MySQL |
| `vendor-prod` | `composer install --no-dev` | Dependency produksi saja, tanpa Pest atau Faker |
| `assets` | `node:22-alpine`, `npm run build` (Vite/Tailwind) | Node hanya dipakai saat build. Image akhir tidak berisi Node |
| `runtime` | Gabungan vendor-prod + kode + `public/build`, `USER www-data`, `HEALTHCHECK`, entrypoint | Image produksi **225 MB**, sedangkan image test **311 MB** ([`02`](bukti/02-build-runtime.txt)). Berjalan sebagai user non-root ([`06`](bukti/06-isolasi-network-dan-user.txt)) |

Detail penting:
- **Layer caching:** `composer.json`/`composer.lock` disalin sebelum `COPY . .`. Selama dependency tidak berubah, `composer install` diambil dari cache dan build jadi jauh lebih cepat.
- **`HEALTHCHECK` di image:** `wget http://127.0.0.1:8000/health`, sehingga Docker tahu kapan app benar-benar siap.
- **`ADD` + `RUN chmod`** (sebelumnya `ADD --chmod`): `--chmod` hanya didukung BuildKit. Setelah diganti, image bisa dibangun di Docker mana pun, termasuk agent Jenkins tanpa buildx.

### Step 2: Entrypoint migrasi dan seeder otomatis
File: [`container/docker/entrypoint.sh`](container/docker/entrypoint.sh)

```sh
php artisan migrate --force      # skema terbaru
php artisan db:seed --force      # link contoh demo01, portfolio, nonaktif, kedaluwarsa
exec "$@"                        # lalu jalankan server (CMD)
```

| | |
|---|---|
| **Masalah** | Sebelumnya migrasi harus dijalankan manual (`docker compose exec app php artisan migrate`). Pada deploy baru, `/demo01` membalas **500** karena tabel belum ada, sehingga Smoke Test 302 di Jenkins pasti gagal |
| **Solusi** | Container app menjalankan migrate dan seed sebelum `php artisan serve`. `depends_on: service_healthy` menjamin MySQL sudah siap |
| **Aman dijalankan berulang** | Migrasi yang sudah jalan dilewati ("Nothing to migrate"), dan seeder memakai `updateOrCreate`, jadi tidak ada data ganda ([`08`](bukti/08-persistensi-dan-restart.txt)) |
| **Bisa dimatikan** | Set `RUN_MIGRATIONS=false` atau `RUN_SEEDER=false` di `.env` |
| **Bukti** | Database dikosongkan (`down -v`), lalu `up`, dan `/demo01` langsung **302** tanpa langkah manual ([`03`](bukti/03-deploy-baru-auto-migrate.txt), [`04`](bukti/04-health-dan-redirect-302.txt)) |

### Step 3: `.dockerignore`
File: [`container/.dockerignore`](container/.dockerignore)

Mencegah `.env` (berisi password dan `APP_KEY`), `vendor`, `node_modules`, `public/build`, cache, dan log ikut masuk ke image. Pengecualian `!.env.example` diperlukan karena stage `test` menyalin file itu menjadi `.env`.

### Step 4: compose.yaml (3 service)
File: [`container/compose.yaml`](container/compose.yaml)

| Bagian | Alasan |
|---|---|
| `image: ${PENDEKIN_IMAGE:-nielldd/pendekin-app}:${IMAGE_TAG:-latest}` | Yang di-deploy adalah image dari Docker Hub. Jenkins bisa men-deploy tag build tertentu lewat `IMAGE_TAG` |
| `env_file: ${DEPLOY_ENV_FILE:-.env}` | Rahasia dibaca dari `.env`. Di Jenkins, path-nya bisa diarahkan ke Secret file |
| `${DB_PASSWORD:?...}` | Compose langsung **menolak jalan** jika password belum diisi, daripada diam-diam memakai password kosong |
| `db`: MySQL 8.4, user aplikasi `pendekin` terpisah dari root | App tidak memakai akun root database |
| Healthcheck db: `mysqladmin ping -h 127.0.0.1` | Lewat TCP, jadi tidak terkecoh oleh server sementara saat inisialisasi MySQL |
| `redis`: `redis:7-alpine`, healthcheck `redis-cli ping`, hanya di `internal` | Memenuhi tantangan K01 |
| `CACHE_STORE`, `SESSION_DRIVER`, `QUEUE_CONNECTION` = redis | Cache redirect, session, dan antrean memakai Redis |
| `depends_on: db & redis service_healthy` | App baru start setelah kedua dependensinya siap |
| `restart: unless-stopped` | Container hidup lagi otomatis setelah crash atau reboot |

### Step 5: Manajemen rahasia
- `.env` ada di `.gitignore` dan **tidak pernah ada di riwayat commit** ([`09`](bukti/09-git-env-aman-dan-commit.txt)).
- `.env.example` berisi `APP_KEY`, `DB_PASSWORD`, dan `DB_ROOT_PASSWORD` yang **kosong**.
- Di Jenkins, isi `.env` produksi disimpan sebagai Secret file credential (`pendekin-deploy-env`).

### Step 6: Build dan uji
```bash
docker build --target test -t pendekin:test .
docker run --rm pendekin:test                                   # 28 passed
docker build --target runtime -t nielldd/pendekin-app:local .
```

### Step 7: Verifikasi stack

| Uji | Hasil | Bukti |
|---|---|---|
| Deploy dari database kosong | app, db, redis **healthy**; migrate + seed otomatis | [`03`](bukti/03-deploy-baru-auto-migrate.txt) |
| `GET /health` | `200 {"status":"ok","database":"connected","cache":"connected"}` | [`04`](bukti/04-health-dan-redirect-302.txt) |
| `GET /demo01` | **302** → `https://example.com/demo` | [`04`](bukti/04-health-dan-redirect-302.txt) |
| Link nonaktif / kedaluwarsa | **410** | [`04`](bukti/04-health-dan-redirect-302.txt) |
| Kode tidak ada | 404 | [`04`](bukti/04-health-dan-redirect-302.txt) |
| Cache Redis | Redis kosong → setelah redirect muncul key `link:demo01` (TTL 3600 detik) | [`05`](bukti/05-redis-cache-redirect.txt) |
| Isolasi | `internal = true`; db+redis tidak bisa ping internet; hanya app yang punya port host | [`06`](bukti/06-isolasi-network-dan-user.txt) |
| User app | `www-data` (non-root) | [`06`](bukti/06-isolasi-network-dan-user.txt) |
| DB dimatikan | `/health` → **503**, lalu kembali 200 setelah DB dinyalakan | [`07`](bukti/07-health-503-db-mati.txt) |
| `down` lalu `up` | Data link tetap ada (volume `db_data`); "Nothing to migrate" | [`08`](bukti/08-persistensi-dan-restart.txt) |

---

## 4. Integrasi dengan pipeline Jenkins

| Stage Jenkins | Memakai hasil kerja container |
|---|---|
| Test | `docker build --target test` lalu `docker run --rm` (stage `test`) |
| Build Image | `docker build --target runtime -t $IMAGE:$BUILD_NUMBER -t $IMAGE:latest` |
| Push Image | Push ke `nielldd/pendekin-app` |
| Deploy | `docker compose pull app && docker compose up -d`; migrasi dan seeder otomatis oleh entrypoint |
| Smoke Test | `curl -fsS http://<host>:<APP_PORT>/health` dan memastikan `/demo01` membalas **302** |

Catatan untuk DevOps (ditemukan saat pengujian):
- Smoke Test saat ini memanggil `/r/test123`. Route itu tidak ada sehingga membalas **404**. Gunakan `/demo01` dan **hanya terima 302**.
- Port Smoke Test (8090) harus sama dengan `APP_PORT` di `.env` server. Ketentuan meminta Smoke Test memanggil `/health`.
- Stage Deploy perlu menyalin Secret file `.env` (atau `DEPLOY_ENV_FILE`) sebelum `docker compose`.

---

## 5. Cara mereproduksi

```bash
git clone https://github.com/danil020/pendekin.git && cd pendekin
cp .env.example .env
# isi APP_KEY (base64:...), DB_PASSWORD, DB_ROOT_PASSWORD
docker compose config -q            # validasi
docker compose up -d --wait         # menarik image dari Docker Hub
docker compose ps
curl -i http://localhost:8000/health
curl -i http://localhost:8000/demo01   # 302
```

## Struktur repo ini

```
container/   salinan Dockerfile, compose.yaml, .dockerignore, .env.example, docker/entrypoint.sh
bukti/       output asli dari setiap pengujian (01–09)
```

---

## Dokumentasi screenshot

Screenshot setiap langkah (diambil di laptop Windows) ada di [`screenshots/`](screenshots/README.md). Halaman itu berisi daftar perintah, apa yang harus terlihat di tiap gambar, dan galeri untuk laporan.
