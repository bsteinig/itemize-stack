# Unified production image: Fastify API + built React SPA in one container.
#
# The API server serves the SPA from STATIC_ROOT (see itemize-graphql/src/index.ts).
# The frontend is built without VITE_API_URL/VITE_GRAPHQL_URL so it defaults to
# same-origin URLs — exactly what a single container provides.
#
# Build from the repo root (submodules must be checked out):
#   docker build -t ghcr.io/bsteinig/itemize-stack:latest .
#
# CI passes ITEMIZE_VERSION and ITEMIZE_COMMIT (scripts/ci/image-version.sh);
# local builds report "development". See docs/releasing.md.

# ---- Frontend build ----
# Keep the build and runtime on the same Node LTS and pinned package manager.
FROM node:24.21.0-alpine AS web-builder
RUN npm install -g pnpm@10.34.5
WORKDIR /web
COPY itemize-web/package.json itemize-web/pnpm-lock.yaml itemize-web/pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile
COPY itemize-web/ .
ARG ITEMIZE_VERSION=development
RUN VITE_ITEMIZE_VERSION="$ITEMIZE_VERSION" pnpm build

# ---- Backend build ----
FROM node:24.21.0-alpine AS api-builder
RUN apk add --no-cache python3 make g++
WORKDIR /app
RUN npm install -g pnpm@10.34.5
COPY itemize-graphql/package.json itemize-graphql/pnpm-lock.yaml itemize-graphql/pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile
COPY itemize-graphql/ .
RUN pnpm build

# ---- Runtime ----
FROM node:24.21.0-alpine AS runner
RUN apk add --no-cache tini
WORKDIR /app
RUN npm install -g pnpm@10.34.5

RUN addgroup -g 1001 -S nodejs && \
    adduser -S nodejs -u 1001

COPY --chown=1001:1001 itemize-graphql/package.json itemize-graphql/pnpm-lock.yaml ./

# node_modules from builder (includes built native bindings)
COPY --from=api-builder --chown=1001:1001 /app/node_modules ./node_modules
COPY --from=api-builder --chown=1001:1001 /app/dist ./dist
COPY --from=api-builder --chown=1001:1001 /app/drizzle ./drizzle
COPY --from=api-builder --chown=1001:1001 /app/drizzle.config.ts ./drizzle.config.ts

# Built SPA, served by the API server via STATIC_ROOT
COPY --from=web-builder --chown=1001:1001 /web/dist ./public
ENV STATIC_ROOT=/app/public

COPY docker/entrypoint.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/entrypoint.sh

RUN mkdir -p /app/data && chown nodejs:nodejs /app /app/data

# Declared last so a new version doesn't invalidate earlier runtime layers.
ARG ITEMIZE_VERSION=development
ARG ITEMIZE_COMMIT=
ENV ITEMIZE_VERSION=$ITEMIZE_VERSION \
    ITEMIZE_COMMIT=$ITEMIZE_COMMIT

USER nodejs

EXPOSE 4000

ENTRYPOINT ["/sbin/tini", "--", "/usr/local/bin/entrypoint.sh"]
CMD ["node", "dist/index.js"]
