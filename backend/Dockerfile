# Dockerfile untuk Mengaji API Gateway & OTA Dataset Server
FROM node:22-alpine

WORKDIR /app

# Salin konfigurasi dependensi dan instal paket produksi
COPY package.json ./
RUN npm install --omit=dev && npm cache clean --force

# Salin kode sumber server
COPY server.js ./

# Buat direktori data untuk volume persisten
RUN mkdir -p /data/datasets /data/cache/quran /data/cache/sholat /data/cache/mosques && \
    chown -R node:node /app /data

USER node

EXPOSE 8095

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8095/api/v1/health || exit 1

CMD ["node", "server.js"]
