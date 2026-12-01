# 1. Base image: PHP 8.3 di atas Linux Alpine
FROM php:8.3-cli-alpine

# 2. Folder kerja di dalam image
WORKDIR /www

# 3. Salin file dari laptop ke dalam image
COPY index.php .

# 4. Jalankan sebagai user biasa, bukan root
USER www-data

# 5. Port yang dipakai aplikasi
EXPOSE 8080

# 6. Perintah yang dijalankan saat container start
CMD ["php", "-S", "0.0.0.0:8080", "-t", "/www"]
