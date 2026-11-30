# Screenshot Dokumentasi: Pendekin (Container Engineer)

Screenshot diambil oleh **Hanabilla** di laptop Windows (PowerShell, Docker Desktop, browser), dengan urutan sesuai panduan Windows (Bagian B). Simpan setiap gambar di folder ini **dengan nama file persis seperti di tabel**, supaya langsung tampil di halaman ini.

**Cara mengambil screenshot:** tekan `Win + Shift + S`, lalu pilih area. Snipping Tool otomatis menyimpan ke `C:\Users\<nama>\Pictures\Screenshots`. Ganti nama filenya sesuai tabel.

**Aturan:**
- Jangan sampai **isi `.env`, `APP_KEY`, password, atau token** ikut terlihat. Tutup atau sensor dulu sebelum menyimpan.
- Usahakan perintah **dan** hasilnya terlihat dalam satu gambar.
- Format PNG, cukup jendela terminal atau browser saja.

---

## Daftar screenshot

| No | File | Langkah | Yang harus terlihat |
|---|---|---|---|
| 01 | `01-docker-version.png` | `docker version` dan `docker compose version` | Client + Server (Docker Desktop), compose v2 |
| 02 | `02-docker-desktop-running.png` | Buka Docker Desktop | Status **Engine running** |
| 03 | `03-git-log-branch.png` | `git log --oneline -5` di `C:\dev\pendekin` | Commit `container: entrypoint ...` dan `container: ganti ADD --chmod ...` |
| 04 | `04-env-aman.png` | `git check-ignore -v .env`, `git status`, `docker compose config -q` | `.gitignore:...:.env`, `.env` tidak muncul di status, config tanpa error |
| 05 | `05-build-test.png` | `docker build --target test -t pendekin:test .` | Build `FINISHED` tanpa error |
| 06 | `06-run-test.png` | `docker run --rm pendekin:test` | `Tests: 28 passed` |
| 07 | `07-build-runtime.png` | `docker build --target runtime -t nielldd/pendekin-app:local .` | Build selesai tanpa error |
| 08 | `08-docker-images.png` | `docker images \| Select-String pendekin` | Image runtime sekitar 225 MB, image test sekitar 311 MB |
| 09 | `09-compose-up.png` | `docker compose up -d --wait` | db, redis, dan app `Healthy` |
| 10 | `10-compose-ps.png` | `docker compose ps` | 3 service **(healthy)**, hanya app yang punya port `8000` |
| 11 | `11-auto-migrate.png` | `docker compose logs app` | `[entrypoint] php artisan migrate --force`, migrasi `DONE`, `Server running` |
| 12 | `12-health-200.png` | `curl.exe -i http://localhost:8000/health` | `200` dan `"database":"connected","cache":"connected"` |
| 13 | `13-redirect-302.png` | `curl.exe -i http://localhost:8000/demo01` | `HTTP/1.1 302 Found` dan `Location: https://example.com/demo` (**tantangan K01**) |
| 14 | `14-link-410-404.png` | `curl.exe -s -o NUL -w "%{http_code}\`n" http://localhost:8000/nonaktif` lalu ulangi untuk `/tidakada` | `410` dan `404` |
| 15 | `15-browser.png` | Buka `http://localhost:8000` di browser | Halaman Pendekin tampil |
| 16 | `16-redis-cache.png` | `docker compose exec redis redis-cli -n 1 FLUSHDB`, lalu `curl.exe -s -o NUL http://localhost:8000/demo01`, lalu `docker compose exec redis redis-cli -n 1 --scan` | Key `...link:demo01` muncul (**tantangan K01**) |
| 17 | `17-isolasi-network.png` | `docker network inspect pendekin_internal --format "{{.Internal}}"` lalu `docker run --rm --network pendekin_internal alpine ping -c1 -W2 8.8.8.8` | `true` dan `Network unreachable` |
| 18 | `18-non-root.png` | `docker compose exec app whoami` | `www-data` |
| 19 | `19-health-503.png` | `docker compose stop db` lalu `curl.exe -i http://localhost:8000/health` | `503` |
| 20 | `20-health-pulih.png` | `docker compose start db`, tunggu sebentar, lalu ulangi curl | Kembali `200` |
| 21 | `21-persistensi.png` | `docker compose down`, `docker compose up -d --wait`, lalu `docker compose exec db mysql -upendekin -p pendekin -e "SELECT code, original_url FROM links"` | Data link masih ada, dan log app menampilkan `Nothing to migrate` |
| 22 | `22-github-pr.png` | Buka `https://github.com/danil020/pendekin/pull/9` | PR #9 oleh `hanabilla`, 2 commit (status **Open** atau **Merged**) |
| 23 | `23-repo-dokumentasi.png` | Buka `https://github.com/hanabilla/pendekin-container` | README, folder `container/`, `bukti/`, `screenshots/` |

---

## Galeri

### Persiapan
![01 docker version](01-docker-version.png)
![02 Docker Desktop running](02-docker-desktop-running.png)
![03 git log](03-git-log-branch.png)
![04 env aman](04-env-aman.png)

### Build dan test
![05 build test](05-build-test.png)
![06 run test](06-run-test.png)
![07 build runtime](07-build-runtime.png)
![08 docker images](08-docker-images.png)

### Menjalankan stack
![09 compose up](09-compose-up.png)
![10 compose ps](10-compose-ps.png)
![11 auto migrate](11-auto-migrate.png)
![12 health 200](12-health-200.png)
![13 redirect 302](13-redirect-302.png)
![14 link 410 dan 404](14-link-410-404.png)
![15 browser](15-browser.png)

### Tantangan K01 dan keamanan
![16 redis cache](16-redis-cache.png)
![17 isolasi network](17-isolasi-network.png)
![18 non-root](18-non-root.png)
![19 health 503](19-health-503.png)
![20 health pulih](20-health-pulih.png)
![21 persistensi](21-persistensi.png)

### Kolaborasi
![22 PR GitHub](22-github-pr.png)
![23 repo dokumentasi](23-repo-dokumentasi.png)
