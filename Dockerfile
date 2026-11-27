# syntax=docker/dockerfile:1
# Web/PWA estatica (nuxt generate). NUXT_PUBLIC_API_BASE queda fijada en el build: la consume el navegador.
FROM node:24-alpine@sha256:116b800c3754b440ee0aa3ed2f20f5bf3d99a554bfd9adeea09ea8017f6e85f5 AS build
RUN corepack enable
WORKDIR /app
COPY package.json pnpm-lock.yaml ./
RUN --mount=type=cache,id=pnpm,target=/root/.local/share/pnpm/store \
    pnpm install --frozen-lockfile --ignore-scripts
COPY . .
ARG NUXT_PUBLIC_API_BASE=http://localhost:8400/api/v1
ENV NUXT_PUBLIC_API_BASE=$NUXT_PUBLIC_API_BASE NUXT_TELEMETRY_DISABLED=1
RUN pnpm run generate

FROM alpine:3.24@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf AS caddy
COPY --from=caddy:2-alpine@sha256:003a97808e781aa9f7e75cc2f43d34d461099031faf5e20faefb9f61126836f0 /usr/bin/caddy /usr/bin/caddy
RUN apk add --no-cache upx && upx --best --lzma /usr/bin/caddy

FROM alpine:3.24@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
RUN addgroup -S web && adduser -S -G web -H -h /srv web
COPY --from=caddy /usr/bin/caddy /usr/bin/caddy
COPY docker/Caddyfile /etc/caddy/Caddyfile
COPY --from=build --chown=web:web /app/.output/public /srv
ENV XDG_DATA_HOME=/tmp XDG_CONFIG_HOME=/tmp
USER web
EXPOSE 4321
HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=5 \
  CMD ["wget", "-qO-", "http://127.0.0.1:4321/"]
CMD ["caddy", "run", "--config", "/etc/caddy/Caddyfile", "--adapter", "caddyfile"]
