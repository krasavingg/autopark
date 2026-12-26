FROM node:22-bookworm-slim AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY tsconfig.json ./
COPY src ./src
COPY test ./test
RUN npm run build && npm prune --omit=dev --no-audit --no-fund

FROM node:22-bookworm-slim
WORKDIR /app
ENV NODE_ENV=production
RUN apt-get update && apt-get install -y --no-install-recommends aapt apksigner default-jre-headless \
    && apksigner version && aapt version \
    && rm -rf /var/lib/apt/lists/* \
    && install -d -o node -g node -m 700 /app/apk-data
COPY --from=build --chown=node:node /app/node_modules ./node_modules
COPY --from=build --chown=node:node /app/dist/src ./dist/src
COPY --chown=node:node sql ./sql
COPY --chown=node:node admin ./admin
USER node
EXPOSE 3000
CMD ["node","dist/src/main.js"]
