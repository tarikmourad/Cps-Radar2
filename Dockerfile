FROM node:24-slim

# Dépendances système pour Playwright (scraper Chrome)
RUN apt-get update && apt-get install -y \
  libnss3 libnspr4 libatk1.0-0 libatk-bridge2.0-0 \
  libcups2 libdrm2 libdbus-1-3 libxkbcommon0 \
  libxcomposite1 libxdamage1 libxfixes3 libxrandr2 \
  libgbm1 libasound2 libpango-1.0-0 libpangocairo-1.0-0 \
  ca-certificates fonts-liberation wget \
  && rm -rf /var/lib/apt/lists/*

# Installer pnpm
RUN npm install -g pnpm@10 playwright

WORKDIR /app

# Copier les manifestes de paquets d'abord (cache Docker optimisé)
COPY pnpm-workspace.yaml package.json ./
COPY artifacts/api-server/package.json ./artifacts/api-server/
COPY artifacts/cps-machines-radar/package.json ./artifacts/cps-machines-radar/
COPY lib/api-spec/package.json ./lib/api-spec/
COPY lib/api-client-react/package.json ./lib/api-client-react/
COPY lib/api-zod/package.json ./lib/api-zod/
COPY lib/db/package.json ./lib/db/

# Supprimer les exclusions ARM64 (Mac Apple Silicon) du workspace
RUN sed -i '/"rollup>@rollup\/rollup-linux-arm64/d' pnpm-workspace.yaml && \
    sed -i '/"esbuild>@esbuild\/linux-arm64/d' pnpm-workspace.yaml && \
    sed -i '/"lightningcss>lightningcss-linux-arm64/d' pnpm-workspace.yaml && \
    sed -i '/"@tailwindcss\/oxide>@tailwindcss\/oxide-linux-arm64/d' pnpm-workspace.yaml

RUN pnpm install --no-frozen-lockfile

# Copier tout le code source
COPY . .

# Installer le navigateur Chromium pour le scraper
RUN playwright install chromium

# Construire le frontend React
RUN BASE_PATH=/ PORT=3000 pnpm --filter @workspace/cps-machines-radar run build

# Construire l'API Express
RUN pnpm --filter @workspace/api-server run build

EXPOSE 3000

# Appliquer le schéma DB puis démarrer le serveur
CMD pnpm --filter @workspace/db run push && \
    PORT=3000 NODE_ENV=production node artifacts/api-server/dist/index.mjs
