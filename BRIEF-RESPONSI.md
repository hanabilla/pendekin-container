# Brief Responsi: Hanabilla (Container Engineer, K01 Pendekin)

Catatan persiapan presentasi. Berisi penjelasan konsep, alur presentasi sekitar 7 menit, perintah demo, dan jawaban untuk pertanyaan yang mungkin muncul.

---

## Bagian 1: Penjelasan (pahami dulu)

### 1.1 Peran Container Engineer dalam satu kalimat
> "Saya membungkus aplikasi Pendekin (Laravel 13 + MySQL + Redis) menjadi image Docker yang aman dan teruji, menyusun `compose.yaml` untuk tiga service, dan memastikan setiap deploy langsung siap pakai, termasuk migrasi database otomatis, supaya pipeline Jenkins tinggal menarik image dan menjalankannya."

Posisi di kelompok:
```
Backend menulis kode Laravel + test
        ↓
Container Engineer (Hanabilla): Dockerfile, compose.yaml, entrypoint.sh, .dockerignore
        ↓
DevOps (danil020): Jenkinsfile → Test → Build → Push (nielldd/pendekin-app) → Deploy → Smoke Test
```

### 1.2 File dan fungsinya

| File | Fungsi | Poin penting |
|---|---|---|
| `Dockerfile` | Resep image | 5 stage, runtime sebagai `www-data`, `HEALTHCHECK` ke `/health` |
| `docker/entrypoint.sh` | Dijalankan setiap container start | `migrate --force` + `db:seed --force`, lalu menjalankan server (**PR #9 Hanabilla**) |
| `compose.yaml` | Menjalankan app + db + redis | 2 network (`public`, `internal`), healthcheck, `service_healthy`, volume `db_data` |
| `.dockerignore` | File yang tidak masuk image | `.env`, `vendor`, `node_modules`, `.git` |
| `.env.example` | Contoh konfigurasi | `.env` asli ada di `.gitignore` |

### 1.3 Dockerfile: 5 stage
```
php-base    : php:8.3-cli-alpine + ekstensi (pdo_mysql, pdo_sqlite, pcntl, bcmath, zip) + Composer
test        : php-base + semua dependency + kode → CMD php artisan test
vendor-prod : composer install --no-dev (tanpa paket development)
assets      : node:22-alpine → npm run build (Vite + Tailwind)  ← hanya saat build
runtime     : php-base + vendor-prod + public/build
              USER www-data, HEALTHCHECK wget /health
              ENTRYPOINT entrypoint.sh, CMD php artisan serve :8000
```
Alasan desainnya:
- **Stage test:** Jenkins cukup punya Docker, tidak perlu PHP atau Composer. Hasilnya **28 test passed**.
- **Stage assets terpisah:** Node.js hanya dipakai untuk build CSS/JS. Image runtime tidak membawa Node, sehingga hanya **225 MB** dibanding image test 311 MB.
- **`vendor-prod`:** paket development (PHPUnit dan sejenisnya) tidak ikut ke produksi.
- **`USER www-data`:** aplikasi tidak berjalan sebagai root.
- **`HEALTHCHECK`** di image: status healthy tetap terlihat walaupun image dijalankan tanpa compose.

### 1.4 Entrypoint migrasi otomatis (kontribusi utama, PR #9)
```sh
php artisan migrate --force      # buat/ubah tabel
php artisan db:seed --force      # isi data contoh (demo01, dll)
exec "$@"                        # lalu jalankan php artisan serve
```
- **Masalah yang ditemukan:** deploy di server baru dengan database kosong membuat `/demo01` membalas **500**, karena tabel belum ada. Akibatnya Smoke Test tantangan K01 (harus 302) pasti gagal.
- **Solusi:** entrypoint menjalankan migrate + seed setiap container start.
- **Aman diulang (idempoten):** start berikutnya hanya menampilkan `Nothing to migrate`, dan data tidak duplikat.
- **Bisa dimatikan:** dengan `RUN_MIGRATIONS=false` / `RUN_SEEDER=false`.
- **`set -e`:** kalau migrasi gagal, container berhenti dan tidak pernah healthy, sehingga pipeline ikut gagal.
- **Perbaikan tambahan di PR yang sama:** `ADD --chmod` diganti `ADD` + `RUN chmod`, supaya bisa di-build di Docker tanpa BuildKit.

### 1.5 compose.yaml
```
                ┌────────────── network public ──────────────┐
pengguna ─────► │ app (nielldd/pendekin-app)  port 8000       │
                └──────────────┬──────────────────────────────┘
                               │ network internal (internal: true)
                   ┌───────────┴───────────┐
                   │                       │
            db mysql:8.4             redis:7-alpine
            volume db_data           cache + session
```
| Ketentuan | Implementasi |
|---|---|
| App + DB | `app` + `db` (MySQL 8.4) |
| **Tantangan K01:** Redis service ketiga, hanya di network internal | `redis` hanya di `internal`, tanpa port ke host |
| Network backend `internal` | `internal: internal: true` |
| Volume DB | `db_data:/var/lib/mysql` |
| Healthcheck | db: `mysqladmin ping`, redis: `redis-cli ping`, app: `HEALTHCHECK` di Dockerfile |
| `depends_on: service_healthy` | App menunggu db **dan** redis |
| `restart: unless-stopped` | Ketiga service |
| `image:` dari Docker Hub | `${PENDEKIN_IMAGE:-nielldd/pendekin-app}:${IMAGE_TAG:-latest}` |
| Rahasia | `${DB_PASSWORD:?...}`: compose menolak berjalan kalau password kosong |

### 1.6 Hubungan dengan pipeline Jenkins
| Stage | Bagian dari pekerjaan container |
|---|---|
| Test | `docker build --target test`, lalu `docker run` (28 test) |
| Build Image | `docker build --target runtime`, tag nomor build + `latest` |
| Push | Ke `nielldd/pendekin-app` |
| Deploy | `docker compose up -d`. Migrasi berjalan otomatis lewat entrypoint |
| Smoke Test | `/health` (200/503) dan **`/demo01` harus 302** (tantangan K01) |

### 1.7 Angka yang perlu diingat
- **28** test passed
- Image runtime **225 MB**, image test **311 MB**
- **3** service, **2** network, **1** volume
- Waktu start: db dan redis healthy ±12 detik, app ±17 detik
- Key Redis: `pendekin-database-pendekin-cache-link:demo01`
- Seeder: 4 link (`demo01` 302, `portfolio`, `nonaktif` 410, `kedaluwarsa` 410)
- **PR #9**, merged 30 Nov

---

## Bagian 2: Alur presentasi (±7 menit)

Siapkan sebelum mulai: Docker Desktop **Engine running**, PowerShell di `C:\dev\pendekin` (branch `main`, sudah `git pull`), stack sudah jalan (`docker compose up -d --wait`), dan tab browser untuk PR #9, repo dokumentasi, serta `localhost:8000`. Font terminal dibesarkan. Jangan buka `.env`.

### Menit 0–1: Pembuka
> "Saya Hanabilla, Container Engineer kelompok K01 Pendekin, aplikasi pemendek URL. Tugas saya membuat image Docker, menyusun compose untuk tiga service termasuk Redis sebagai tantangan K01, dan memastikan deploy langsung siap tanpa langkah manual."

Tunjukkan repo dokumentasi `github.com/hanabilla/pendekin-container`.

### Menit 1–2.5: Dockerfile
> "Dockerfile ini punya lima stage. Stage test menjalankan 28 test di dalam container. Node hanya dipakai di stage assets untuk build CSS dan JS, jadi tidak ikut ke image akhir. Image runtime berjalan sebagai www-data dan punya healthcheck sendiri."

### Menit 2.5–3.5: Entrypoint (cerita masalah dan solusi)
Buka `docker/entrypoint.sh` dan PR #9.
> "Saat menguji deploy dari database kosong, /demo01 error 500 karena tabel belum dibuat, padahal Smoke Test K01 butuh 302. Saya tambahkan entrypoint yang menjalankan migrate dan seed otomatis setiap start. Aman diulang: start berikutnya hanya 'Nothing to migrate'. Ini saya ajukan lewat PR #9 dan sudah di-merge."

### Menit 3.5–4.5: compose.yaml
> "Ada tiga service. Database dan Redis hanya di network internal, tanpa port ke host. App menunggu keduanya healthy. Data MySQL disimpan di volume. Password wajib diisi lewat .env; kalau kosong, compose menolak jalan."

### Menit 4.5–6.5: Demo langsung
```powershell
docker compose ps
curl.exe -i http://localhost:8000/health
curl.exe -i http://localhost:8000/demo01
docker compose exec redis redis-cli -n 1 --scan
docker network inspect pendekin_internal --format "{{.Internal}}"
docker compose exec app whoami
docker compose stop db
curl.exe -i http://localhost:8000/health
docker compose start db
```
Narasi singkat:
- `ps`: "Tiga service healthy, hanya app yang punya port."
- `/health`: "200, database dan cache connected."
- `/demo01`: "302 ke example.com. Ini syarat Smoke Test K01."
- `--scan`: "Key link:demo01 ada di Redis, jadi redirect di-cache."
- `Internal`: "true, db dan redis terisolasi."
- `whoami`: "www-data, bukan root."
- `stop db`: "503, database disconnected, cache tetap connected. Smoke Test akan gagal kalau deploy rusak."

### Menit 6.5–7: Penutup
> "Semua bukti ada di repo dokumentasi, termasuk screenshot tiap langkah. Kendala lain: build ekstensi PHP gagal di Windows karena jaringan Docker Desktop, diatasi dengan mengatur DNS dan build ulang."

**Rencana cadangan:** kalau demo gagal, buka `screenshots/README.md` di repo dokumentasi dan jelaskan dari screenshot.

---

## Bagian 3: Pertanyaan yang mungkin muncul

**Kenapa Redis harus di network internal saja?**
Redis di sini tidak memakai password, dan hanya app yang membutuhkannya. Kalau port Redis dibuka ke host, siapa pun di jaringan bisa membaca atau menghapus cache dan session. Itu sebabnya tantangan K01 mensyaratkan Redis hanya di network internal.

**Redis dipakai untuk apa?**
Untuk cache data link, supaya redirect berikutnya tidak query ke MySQL. Redis juga dipakai untuk session (`SESSION_DRIVER=redis`) dan queue.

**Kenapa migrasi di entrypoint, bukan di Jenkinsfile?**
Supaya semua cara deploy (Jenkins, manual, atau server lain nanti) selalu mendapat skema database terbaru tanpa langkah tambahan. Jenkinsfile jadi lebih sederhana, dan Smoke Test 302 langsung bisa lulus di deploy pertama.

**Kalau entrypoint dijalankan berkali-kali, data dobel?**
Tidak. `migrate` hanya menjalankan migrasi yang belum pernah dijalankan (`Nothing to migrate`). Seeder memakai `firstOrCreate`, `updateOrCreate`, dan `upsert`, jadi aman diulang. Buktinya, setelah `down`/`up` tabel `links` tetap berisi 4 baris.

**Kalau migrasi gagal?**
`set -e` membuat script berhenti, container keluar, dan tidak pernah healthy. `restart: unless-stopped` akan mencoba lagi, dan Smoke Test pipeline gagal, sehingga masalahnya langsung ketahuan.

**Kenapa 5 stage, tidak satu saja?**
Setiap stage punya kebutuhan berbeda. Test butuh paket dev, assets butuh Node, runtime hanya butuh PHP dan vendor produksi. Dengan multi-stage, image akhir kecil (225 MB) dan tidak membawa alat yang tidak dipakai.

**Kenapa `depends_on: service_healthy`?**
MySQL butuh beberapa detik sampai siap. Tanpa `service_healthy`, app bisa start duluan lalu migrasi gagal karena database belum menerima koneksi.

**Apa bedanya 503 dan 500?**
503 (Service Unavailable) sengaja dikirim `/health` saat dependency mati, dan isinya menjelaskan bagian mana yang mati. Kode ≥ 400 membuat `curl -f` di Smoke Test gagal, jadi pipeline tahu deploy-nya bermasalah.

**Bagaimana rahasia diamankan?**
`.env` ada di `.gitignore` (bukti `git check-ignore`) dan `.dockerignore` (tidak masuk image). Compose memakai `${DB_PASSWORD:?}`, jadi menolak berjalan kalau password kosong. APP_KEY dibuat acak per lingkungan.

**Kenapa image di laptop memakai tag `local`?**
Untuk menguji image hasil build sendiri sebelum pipeline mem-push versi baru ke Docker Hub. `compose.yaml` membaca `IMAGE_TAG`. Di server Jenkins nilainya nomor build atau `latest`.

**Kenapa tidak memakai `build:` di compose?**
Ketentuan tugas meminta `image:` dari Docker Hub, supaya yang di-deploy sama persis dengan image yang sudah lolos stage Test di pipeline. Server deploy tidak perlu build ulang.

---

## Bagian 4: Checklist sebelum responsi
- [ ] `git checkout main && git pull` di `C:\dev\pendekin`
- [ ] Docker Desktop **Engine running**
- [ ] `docker compose up -d --wait`, lalu `docker compose ps` menunjukkan 3 service **healthy**
- [ ] `curl.exe -i http://localhost:8000/demo01` membalas **302**
- [ ] Tab browser: PR #9, repo dokumentasi, `localhost:8000`
- [ ] `.env` **tidak** dibuka di layar
- [ ] Font terminal cukup besar
