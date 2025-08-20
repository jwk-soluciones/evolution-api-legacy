# ---- build ----
FROM node:20-bullseye AS build
WORKDIR /app

# Herramientas para compilar nativos + libvips del sistema
RUN apt-get update && apt-get install -y \
  git build-essential python3 pkg-config libvips-dev \
  && rm -rf /var/lib/apt/lists/*

# Traemos el código fuente de Evolution API
ARG EVOLUTION_VERSION=v2.3.1
RUN git clone --depth=1 --branch ${EVOLUTION_VERSION} https://github.com/EvolutionAPI/evolution-api.git .

# Evitar prebuilds con instrucciones modernas (SSE4.1/4.2)
ENV npm_config_build_from_source=true \
    SHARP_FORCE_GLOBAL_LIBVIPS=1

# Instalar deps prod y compilar TS → JS
RUN npm ci --omit=dev && npm run build

# ---- runtime ----
FROM node:20-bullseye
WORKDIR /evolution

# libvips en runtime (sharp lo necesita)
RUN apt-get update && apt-get install -y libvips && rm -rf /var/lib/apt/lists/*

# Copiamos lo necesario
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY --from=build /app/prisma ./prisma
COPY --from=build /app/package.json ./package.json
COPY --from=build /app/runWithProvider.js ./runWithProvider.js

ENV NODE_ENV=production
# Igual que la imagen oficial: migrar, generar, levantar
CMD ["sh","-lc","npm run db:deploy && npm run db:generate && npm run start:prod"]
