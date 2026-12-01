# Persiapan Tanya Jawab: Hanabilla (Container Engineer, Pendekin)

Daftar pertanyaan yang kemungkinan muncul saat responsi, beserta jawaban singkat yang bisa diucapkan. Bagian **Dasar** berisi istilah dan langkah membuat Docker dari nol, bagian **A** berisi teori Docker, dan bagian **B** berisi pertanyaan seputar project Pendekin. Pertanyaan yang ditandai ⭐ adalah bocoran dari kelompok lain.

Screenshot di folder [`screenshots/tanya-jawab/`](screenshots/tanya-jawab/) diambil dari stack Pendekin yang berjalan di server Linux (VPS) dengan kode dan image yang sama (`nielldd/pendekin-app:local`, kode `main` setelah PR #9). Perintahnya sama persis di Windows; bedanya hanya `curl` ditulis `curl.exe` di PowerShell.

---

## Dasar: Istilah penting

| Istilah | Arti singkat | Contoh di Pendekin |
|---|---|---|
| **Docker** | Platform untuk membungkus dan menjalankan aplikasi di dalam container | Seluruh stack Pendekin |
| **Docker Engine (daemon)** | Program di latar belakang yang benar-benar membuat dan menjalankan container | Berjalan di dalam Docker Desktop |
| **Docker CLI** | Perintah `docker ...` di terminal untuk menyuruh Engine | `docker build`, `docker ps` |
| **Docker Desktop** | Aplikasi Docker untuk Windows/Mac, berisi Engine + CLI + tampilan GUI, memakai WSL2 di Windows | Dipakai di laptop Hanabilla |
| **Dockerfile** | File resep berisi instruksi untuk membangun image | `Dockerfile` (5 stage) |
| **Image** | Hasil build Dockerfile: paket read-only berisi OS kecil, runtime, kode, dan library | `nielldd/pendekin-app:local` |
| **Layer** | Lapisan image; satu instruksi Dockerfile = satu layer, bisa di-cache | Ekstensi PHP yang `CACHED` |
| **Tag** | Label versi pada image, ditulis setelah titik dua | `:local`, `:latest`, `:37` |
| **Container** | Image yang sedang dijalankan, terisolasi dari host | `pendekin-app-1` |
| **Registry** | Tempat menyimpan dan berbagi image | Docker Hub |
| **Port mapping** | Meneruskan port host ke port container (`host:container`) | `8000:8000` |
| **Volume** | Penyimpanan permanen di luar container | `pendekin_db_data` |
| **Network** | Jaringan virtual antar container | `public`, `internal` |
| **Docker Compose** | Menjalankan banyak container dari satu file YAML | `compose.yaml` (3 service) |
| **Service** | Satu jenis container di dalam `compose.yaml` | `app`, `db`, `redis` |
| **Entrypoint** | Skrip yang dijalankan setiap kali container start, sebelum CMD | `docker/entrypoint.sh` |

---

## Dasar: Cara membuat Docker dari nol (langkah demi langkah)

Contoh berikut membuat aplikasi web PHP paling sederhana, lalu menjadikannya image dan container. File-nya ada di folder [`contoh-docker/`](contoh-docker/), jadi bisa dicoba sendiri di laptop. Alurnya sama dengan Pendekin, hanya lebih kecil:

```
Tulis kode → Tulis Dockerfile → docker build (jadi IMAGE) → docker run (jadi CONTAINER) → akses di browser
```

### Langkah 1. Install dan cek Docker
Di Windows: install **Docker Desktop**, aktifkan **WSL2**, lalu buka Docker Desktop sampai statusnya *Engine running*. Setelah itu cek di terminal:
```
docker version
docker info
```
![cek instalasi docker](screenshots/tanya-jawab/09-cek-instalasi-docker.png)

`Client` adalah CLI (perintah `docker`), `Server` adalah Docker Engine. Kalau bagian Server muncul, berarti Engine sudah berjalan dan Docker siap dipakai. `docker info` menampilkan jumlah container dan image yang ada.

### Langkah 2. Siapkan kode aplikasi dan Dockerfile
Buat satu folder berisi kode aplikasi (`index.php`) dan file bernama **`Dockerfile`** (tanpa ekstensi).

![isi dockerfile](screenshots/tanya-jawab/10-isi-dockerfile.png)

Arti setiap instruksi:

| Instruksi | Fungsi |
|---|---|
| `FROM php:8.3-cli-alpine` | Image dasar. Kita tidak mulai dari nol, tapi dari image yang sudah berisi Linux Alpine + PHP 8.3. Pendekin memakai base image yang sama. |
| `WORKDIR /www` | Folder kerja di dalam image. Perintah berikutnya dijalankan di folder ini. |
| `COPY index.php .` | Menyalin file dari laptop ke dalam image. |
| `USER www-data` | Container berjalan sebagai user biasa, bukan root (lebih aman). |
| `EXPOSE 8080` | Dokumentasi bahwa aplikasi mendengarkan di port 8080. |
| `CMD [...]` | Perintah yang dijalankan saat container start; di sini menyalakan web server PHP. |

Instruksi lain yang sering dipakai: `RUN` (menjalankan perintah saat build, misalnya install paket), `ENV` (variabel lingkungan), `ADD` (seperti COPY tapi bisa dari URL), `ENTRYPOINT` (skrip yang selalu dijalankan sebelum CMD), dan `HEALTHCHECK`.

### Langkah 3. Build image dengan `docker build`
```
docker build -t contoh-web:1.0 .
```
- `-t contoh-web:1.0` memberi nama `contoh-web` dan tag `1.0`.
- Titik `.` di akhir adalah **build context**, yaitu folder yang dikirim ke Docker (folder saat ini).

![docker build](screenshots/tanya-jawab/11-docker-build.png)

Docker menjalankan instruksi satu per satu (`Step 1/6` sampai `Step 6/6`), dan setiap langkah menghasilkan satu **layer** dengan ID-nya sendiri. Hasil akhirnya image `contoh-web:1.0` berukuran 157MB (sebagian besar dari base image PHP). Pesan `DEPRECATED` di atas hanya peringatan bahwa server ini memakai builder lama; di Docker Desktop yang dipakai adalah BuildKit, sehingga tampilannya berbeda (`[+] Building ... FINISHED`) tapi hasilnya sama.

### Langkah 4. Jalankan container dengan `docker run`, lalu akses
```
docker run -d --name web1 -p 8098:8080 contoh-web:1.0
```
- `-d`: jalan di background.
- `--name web1`: nama container.
- `-p 8098:8080`: port **8098 di host** diteruskan ke port **8080 di container**. Tanpa `-p`, aplikasi tidak bisa diakses dari luar container.

![docker run dan akses](screenshots/tanya-jawab/12-docker-run-dan-akses.png)

- `docker ps` menunjukkan container `Up` dengan port `0.0.0.0:8098->8080/tcp`.
- `curl http://localhost:8098` (atau buka di browser) menampilkan halaman dari dalam container. **Hostname** yang tampil sama dengan ID container, yang membuktikan halaman itu dilayani dari dalam container.
- `docker exec web1 whoami` menjalankan perintah di dalam container yang sedang berjalan: hasilnya `www-data`, sesuai instruksi `USER`.
- `docker exec web1 ls -l /www` menunjukkan file `index.php` yang disalin oleh `COPY`.

### Langkah 5. Kelola siklus hidup container
```
docker logs web1      # lihat log
docker stop web1      # hentikan
docker start web1     # nyalakan lagi
docker rm -f web1     # hapus container
docker rmi contoh-web:1.0   # hapus image
```
![siklus hidup container](screenshots/tanya-jawab/13-siklus-hidup-container.png)

- `docker logs` menampilkan output aplikasi: server PHP start, lalu ada request `GET /` dengan status `200` (dari curl di langkah 4).
- Setelah `stop`, status menjadi `Exited`. Container belum hilang, hanya berhenti, dan bisa dinyalakan lagi dengan `start`.
- `rm -f` menghapus container. `rmi` menghapus image beserta layer-layernya. Image hanya bisa dihapus kalau tidak ada container yang memakainya.

Siklus hidup container: **Created → Running (Up) → Exited (stop) → Running (start) → dihapus (rm)**.

### Langkah 6. Kirim image ke Docker Hub (opsional)
```
docker login
docker tag contoh-web:1.0 USERNAME/contoh-web:1.0
docker push USERNAME/contoh-web:1.0
```
Nama image harus diawali username Docker Hub. Setelah di-push, siapa pun bisa menjalankannya di komputer lain dengan `docker pull` atau langsung `docker run USERNAME/contoh-web:1.0`. Di Pendekin, langkah ini dikerjakan otomatis oleh Jenkins (stage *Push Image*) ke `nielldd/pendekin-app`.

### Langkah 7. Kalau container lebih dari satu: Docker Compose
Menjalankan app + database + cache dengan banyak `docker run` itu merepotkan (harus mengatur network, volume, urutan start, variabel). Docker Compose menuliskan semuanya dalam satu file `compose.yaml`, contohnya:
```yaml
services:
  app:
    image: nielldd/pendekin-app:local
    ports: ["8000:8000"]
    depends_on:
      db: { condition: service_healthy }
  db:
    image: mysql:8.4
    volumes: [db_data:/var/lib/mysql]
volumes:
  db_data:
```
Lalu cukup satu perintah: `docker compose up -d`. Cara ini yang dipakai Pendekin (lihat A2 dan B1).

### Ringkasan alur
| Langkah | Perintah | Hasil |
|---|---|---|
| 1 | `docker version` | Docker siap |
| 2 | (tulis `Dockerfile`) | Resep image |
| 3 | `docker build -t nama:tag .` | **Image** |
| 4 | `docker run -d -p host:container nama:tag` | **Container** berjalan |
| 5 | `docker ps`, `logs`, `exec`, `stop`, `rm` | Mengelola container |
| 6 | `docker push` | Image ada di Docker Hub |
| 7 | `docker compose up -d` | Banyak container sekaligus |

---

## A. Teori Docker

### ⭐ A1. Apa fungsi Docker?
Docker membungkus aplikasi beserta semua kebutuhannya (runtime PHP, ekstensi, library, konfigurasi) ke dalam satu **image**, lalu menjalankannya sebagai **container** yang terisolasi. Manfaatnya:
- **Konsisten:** jalan sama persis di laptop, server Jenkins, dan server produksi. Tidak ada lagi masalah "di laptop saya jalan".
- **Ringan dan cepat:** container berbagi kernel dengan host, jadi start dalam hitungan detik dan tidak butuh OS penuh seperti VM.
- **Terisolasi:** tiap container punya filesystem, network, dan proses sendiri.
- **Mudah diulang:** cukup `docker compose up`, seluruh stack (app, database, cache) langsung berdiri.

Contoh di Pendekin: anggota kelompok tidak perlu meng-install PHP 8.3, MySQL, atau Redis di laptop. Semua sudah ada di image.

### ⭐ A2. Bagaimana cara membuat container baru?
Ada dua cara.

**Cara 1: satu container dengan `docker run`**
```
docker run -d --name contoh-container redis:7-alpine
```
- `-d` artinya berjalan di background (detached).
- `--name` memberi nama container.
- `redis:7-alpine` adalah image yang dipakai. Kalau belum ada di laptop, Docker mengunduhnya dari Docker Hub.

Container lalu bisa dicek (`docker ps`), dipakai (`docker exec`), dihentikan (`docker stop`), dan dihapus (`docker rm`).

![buat container dengan docker run](screenshots/tanya-jawab/04-buat-container-docker-run.png)

Pada gambar, container `contoh-container` dibuat, statusnya `Up`, membalas `PONG` saat di-ping, lalu dihentikan dan dihapus. Perintah terakhir tidak menampilkan apa-apa karena container sudah hilang.

**Cara 2: banyak container sekaligus dengan Docker Compose** (cara yang dipakai di Pendekin)
```
docker compose up -d --wait
```
Compose membaca `compose.yaml`, lalu membuat network, volume, dan semua container sesuai urutan dependency.

![buat container dengan compose](screenshots/tanya-jawab/05-buat-container-compose.png)

Urutan pada gambar:
1. `docker compose down` menghapus 3 container dan 2 network. Volume database tidak ikut terhapus.
2. `docker compose up -d --wait` membuat network `internal` dan `public`, lalu membuat container. **db** dan **redis** start dan ditunggu sampai *Healthy*, baru **app** start (diatur oleh `depends_on: condition: service_healthy`).
3. Hasil akhirnya 3 container berstatus `healthy`.

### ⭐ A3. Secara teknis, bagaimana Docker bekerja?
1. **Dockerfile** berisi resep: base image, perintah install, file yang disalin, user, port, dan perintah start.
2. `docker build` membaca Dockerfile dan menghasilkan **image**. Image tersusun dari **layer**; setiap instruksi menjadi satu layer. Layer yang tidak berubah diambil dari **cache**, sehingga build berikutnya cepat (build pertama Pendekin 656 detik, build berikutnya 34 detik).
3. `docker run` atau `docker compose up` membuat **container** dari image: image read-only ditambah satu lapisan tulis milik container itu.
4. Isolasinya memakai fitur kernel Linux: **namespaces** (proses, network, filesystem terpisah) dan **cgroups** (batas CPU dan memori). Di Windows, Docker Desktop menjalankan kernel Linux ini di dalam **WSL2**.
5. Image disimpan dan dibagikan lewat **registry** seperti Docker Hub (`docker push`, `docker pull`).

### ⭐ A4. Kenapa Docker ada setelah testing di pipeline?
Lihat urutan stage di Jenkinsfile Pendekin:

![stage jenkins](screenshots/tanya-jawab/08-jenkins-stage.png)

`Checkout → Test → Build Image → Push Image → Deploy → Smoke Test`

- **Image produksi hanya boleh dibuat dari kode yang lolos test.** Kalau test gagal, pipeline berhenti di stage Test, sehingga image rusak tidak pernah di-build, tidak masuk Docker Hub, dan tidak ter-deploy.
- **Hemat waktu dan resource:** tidak ada gunanya build dan push image (ratusan MB) kalau kodenya sudah pasti salah.
- **Yang di-push ke registry selalu versi yang sudah terverifikasi.** Setiap tag (nomor build) di Docker Hub adalah versi yang lolos test, jadi aman dipakai untuk rollback.

Catatan penting: di Pendekin, **test pun sudah berjalan di dalam Docker**, yaitu `docker build --target test` lalu `docker run --rm nielldd/pendekin-app:test`. Jadi Docker sebenarnya dipakai sejak stage Test. Yang baru dilakukan setelah test adalah build image **produksi** (`--target runtime`) dan push-nya.

### A5. Apa beda image dan container?
**Image** adalah cetakan atau template yang read-only (seperti class). **Container** adalah instance yang sedang berjalan dari image itu (seperti object). Satu image bisa menjadi banyak container. Contoh: dari image `redis:7-alpine` dibuat `pendekin-redis-1` dan juga `contoh-container`.

### A6. Apa beda container dan virtual machine?
VM membawa sistem operasi penuh (kernel sendiri), ukurannya GB dan boot-nya menit. Container berbagi kernel dengan host dan hanya membawa aplikasi beserta library-nya, ukurannya MB dan start dalam detik. Image app Pendekin hanya 225MB.

### A7. Apa itu Dockerfile, Docker Compose, dan Docker Hub?
- **Dockerfile:** resep untuk membangun **satu image**.
- **Docker Compose (`compose.yaml`):** konfigurasi untuk menjalankan **beberapa container sekaligus** beserta network dan volume-nya.
- **Docker Hub:** registry online tempat menyimpan dan membagikan image (`nielldd/pendekin-app`).

### A8. Apa itu volume? Kenapa database butuh volume?
Isi container hilang saat container dihapus. **Volume** adalah penyimpanan di luar container yang tetap ada walaupun container dihapus. Database Pendekin menyimpan datanya di volume `pendekin_db_data`, sehingga link yang sudah dibuat tidak hilang saat `docker compose down` atau saat deploy ulang.

### A9. Apa itu network di Docker?
Network menentukan container mana yang bisa saling berkomunikasi. Container dalam satu network bisa saling memanggil dengan **nama service** (app menghubungi `db` dan `redis`, bukan alamat IP). Network `internal: true` tidak punya akses keluar maupun dari luar.

### A10. Apa itu multi-stage build?
Satu Dockerfile dengan beberapa `FROM`. Stage awal dipakai untuk build atau test, lalu stage akhir hanya menyalin hasilnya. Image produksi jadi kecil dan tidak membawa alat development. Di Pendekin, Node.js hanya dipakai di stage `assets` untuk build CSS/JS, dan tidak ada di image produksi.

### A11. Apa itu healthcheck?
Perintah yang dijalankan Docker secara berkala untuk mengecek apakah aplikasi di dalam container benar-benar sehat, bukan sekadar prosesnya hidup. Hasilnya terlihat sebagai `(healthy)` atau `(unhealthy)` di `docker ps`.

### A12. Perintah Docker yang sering dipakai
| Perintah | Fungsi |
|---|---|
| `docker build -t nama:tag .` | Membuat image dari Dockerfile |
| `docker images` | Melihat daftar image lokal |
| `docker run -d --name x image` | Membuat dan menjalankan container |
| `docker ps` / `docker ps -a` | Melihat container yang jalan / semua container |
| `docker logs x` | Melihat log container |
| `docker exec -it x sh` | Masuk ke dalam container |
| `docker stop x` / `docker rm x` | Menghentikan / menghapus container |
| `docker push` / `docker pull` | Mengirim / mengambil image dari registry |
| `docker compose up -d` / `down` | Menyalakan / mematikan seluruh stack |

---

## B. Pertanyaan tentang project Pendekin

### B1. Berapa container yang ada di project kalian? Apa saja?
**Tiga container**, satu per service di `compose.yaml`:

![jumlah container](screenshots/tanya-jawab/01-jumlah-container.png)

| Container | Image | Fungsi | Port ke host |
|---|---|---|---|
| `pendekin-app-1` | `nielldd/pendekin-app` | Aplikasi Laravel (web, API, redirect) | Ya (8000) |
| `pendekin-db-1` | `mysql:8.4` | Database: user, link, statistik | Tidak |
| `pendekin-redis-1` | `redis:7-alpine` | Cache redirect dan session (tantangan K01) | Tidak |

Hanya app yang membuka port ke host. Kolom PORTS milik db dan redis hanya port internal container, tidak diteruskan ke laptop.

### B2. Bagaimana cara kalian membuat container-container itu?
1. **Build image app** dari Dockerfile: `docker build --target runtime -t nielldd/pendekin-app:local .`
2. **Image db dan redis** tidak di-build; diambil langsung dari Docker Hub (image resmi `mysql:8.4` dan `redis:7-alpine`).
3. **Jalankan semuanya** dengan `docker compose up -d --wait`. Compose membuat network, volume, lalu container dengan urutan db dan redis dulu, kemudian app (lihat screenshot di A2).
4. Saat app start, **entrypoint** menjalankan `php artisan migrate` dan `db:seed` otomatis, baru server dinyalakan.

### B3. Image apa saja yang kalian buat?
![image lokal](screenshots/tanya-jawab/02-image-lokal.png)

- `pendekin:test` (311MB): hasil `--target test`, hanya untuk menjalankan 28 test. Tidak dipakai untuk menjalankan aplikasi.
- `nielldd/pendekin-app:local` (225MB): hasil `--target runtime`, image produksi yang dijalankan compose.

Image test lebih besar karena membawa dependency development (PHPUnit dan lain-lain). Image produksi lebih ramping karena hanya membawa yang dibutuhkan saat jalan.

### B4. Jelaskan stage di Dockerfile kalian.
![dockerfile stage](screenshots/tanya-jawab/07-dockerfile-stage.png)

| Stage | Isi |
|---|---|
| `php-base` | PHP 8.3 alpine + ekstensi (`pdo_mysql`, `pdo_sqlite`, `pcntl`, `bcmath`, `zip`) + Composer |
| `test` | Dependency lengkap, perintahnya `php artisan test` |
| `vendor-prod` | `composer install --no-dev` |
| `assets` | Node 22, `npm run build` (Vite + Tailwind) |
| `runtime` | php-base + vendor produksi + hasil build aset, `USER www-data`, `EXPOSE 8000`, `HEALTHCHECK`, `ENTRYPOINT` |

### B5. Network apa saja yang ada, dan kenapa dipisah?
![network dan volume](screenshots/tanya-jawab/03-network-dan-volume.png)

- `pendekin_public`: hanya **app**, supaya bisa diakses dari browser.
- `pendekin_internal` (`internal=true`): **app**, **db**, dan **redis**. Tidak bisa diakses dari luar dan tidak bisa mengakses internet.

Tujuannya keamanan: database dan Redis tidak bisa diserang langsung dari luar. Satu-satunya jalan masuk adalah lewat app.

### B6. Data disimpan di mana? Apa yang terjadi kalau container dihapus?
Di volume `pendekin_db_data` (lihat screenshot B5). `docker compose down` menghapus container dan network, tapi volume tetap ada. Setelah `up` lagi, keempat link dari seeder masih ada. Data baru hilang kalau sengaja dihapus dengan `docker compose down -v`.

### B7. Bagaimana kalian memastikan container aman dan sehat?
![detail container app](screenshots/tanya-jawab/06-detail-container-app.png)

- **User non-root:** app berjalan sebagai `www-data`, bukan root. Kalau aplikasi dibobol, penyerang tidak langsung punya akses root.
- **Restart policy `unless-stopped`:** container otomatis hidup lagi kalau crash atau server reboot.
- **Healthcheck:** setiap 15 detik `wget` ke `/health`. Endpoint ini mengecek MySQL dan Redis, dan membalas 503 kalau salah satunya mati.
- **Rahasia di `.env`:** password database dan APP_KEY tidak ditulis di Dockerfile atau compose, dan `.env` masuk `.gitignore`.
- `/demo01` membalas `302` ke `https://example.com/demo`, yang membuktikan aplikasi, database, dan cache bekerja.

### B8. Apa kontribusi utama kamu (PR #9)?
Membuat `docker/entrypoint.sh` yang menjalankan `migrate --force` dan `db:seed --force` sebelum server start. Sebelumnya, deploy ke database kosong membuat semua halaman error 500 karena tabel belum ada, dan Smoke Test tantangan K01 pasti gagal. Sekarang setiap deploy otomatis punya tabel terbaru dan link contoh `demo01`. Entrypoint ini aman dijalankan berulang (**idempoten**): kalau migrasi sudah ada, log-nya `Nothing to migrate.`, dan seeder memakai `firstOrCreate`/`updateOrCreate` sehingga tidak membuat data ganda.

Selain itu, `ADD --chmod` diganti `ADD` + `RUN chmod` supaya Dockerfile tetap bisa di-build tanpa BuildKit.

### B9. Kenapa image yang kamu jalankan bertag `local`, bukan dari Docker Hub?
Saya build dan uji di laptop sendiri dengan tag `local` (`IMAGE_TAG=local` di `.env`), supaya compose memakai image hasil build saya, bukan image lama di Docker Hub. Push ke Docker Hub dilakukan otomatis oleh pipeline Jenkins milik DevOps setelah PR di-merge. Build #29 dan seterusnya di Docker Hub sudah memuat perubahan saya.

### B10. Kenapa Redis dipakai? (Tantangan K01)
Redirect adalah fitur yang paling sering diakses. Data link disimpan di cache Redis (key `pendekin-database-pendekin-cache-link:demo01`), sehingga redirect berikutnya tidak perlu query ke MySQL. Redis juga dipakai untuk session dan queue. Redis hanya ada di network internal dan tidak punya port ke host.

### B11. Apa yang terjadi kalau database mati?
`/health` membalas `503` dengan `"database":"disconnected"`, container app jadi `unhealthy`, dan Smoke Test Jenkins gagal. Setelah database dinyalakan lagi, `/health` kembali `200` tanpa perlu me-restart app.

### B12. Kendala apa yang kamu temui saat mengerjakan?
- **Build pertama di Windows gagal** saat mengunduh `install-php-extensions` karena masalah jaringan atau DNS. Solusinya: atur DNS di Docker Engine, `docker builder prune`, lalu build ulang (berhasil dalam 656 detik).
- **Format baris CRLF di Windows** bisa merusak `entrypoint.sh`. Dicegah dengan `git config core.autocrlf input`.
- **Database kosong saat deploy** menyebabkan error 500. Diselesaikan dengan entrypoint auto-migrate (PR #9).

### B13. Apa perbedaan `docker compose down` dan `docker compose down -v`?
`down` menghapus container dan network saja; volume dan data tetap ada. `down -v` juga menghapus volume, sehingga database kosong lagi. `-v` dipakai saat pengujian untuk mensimulasikan deploy pertama di server baru.

---

## Tips menjawab
- Jawab singkat dulu, lalu beri contoh dari Pendekin. Contoh: "Fungsinya X. Di project kami, misalnya ..."
- Kalau ditanya angka: **3 container**, **2 network**, **1 volume**, **5 stage**, **28 test**, image produksi **225MB**.
- Kalau tidak tahu, jujur saja dan kaitkan dengan bagian yang kamu kerjakan (Dockerfile, compose, entrypoint).
