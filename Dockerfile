# Unified production image: Fastify API + built React SPA in one container.
#
# The API server serves the SPA from STATIC_ROOT (see itemize-graphql/src/index.ts).
# The frontend is built without VITE_API_URL/VITE_GRAPHQL_URL so it defaults to
# same-origin URLs — exactly what a single container provides.
#
# Build from the repo root (submodules must be checked out):
#   docker build -t ghcr.io/bsteinig/itemize-stack:latest .

# ---- Frontend build ----
# pnpm is installed via npm (pinned) rather than corepack: corepack downloads
# the latest pnpm at first use, which breaks offline container startup and
# pulled in pnpm 11 (requires Node >= 22) on the Node 20 stages.
FROM node:22-alpine AS web-builder
RUN npm install -g pnpm@10.30.3
WORKDIR /web
COPY itemize-web/package.json itemize-web/pnpm-lock.yaml ./
RUN pnpm install --frozen-lockfile
COPY itemize-web/ .
RUN pnpm build

# ---- Backend build ----
FROM node:20-alpine AS api-builder
RUN apk add --no-cache python3 make g++ sqlite-dev
WORKDIR /app
RUN npm install -g pnpm@10.30.3
COPY itemize-graphql/package.json itemize-graphql/pnpm-lock.yaml itemize-graphql/pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile
COPY itemize-graphql/ .
RUN pnpm build

# ---- Runtime ----
FROM node:20-alpine AS runner
RUN apk add --no-cache sqlite-libs tini
WORKDIR /app
RUN npm install -g pnpm@10.30.3

RUN addgroup -g 1001 -S nodejs && \
    adduser -S nodejs -u 1001

COPY itemize-graphql/package.json itemize-graphql/pnpm-lock.yaml ./

# node_modules from builder (includes built native bindings)
COPY --from=api-builder /app/node_modules ./node_modules
COPY --from=api-builder /app/dist ./dist
COPY --from=api-builder /app/drizzle ./drizzle
COPY --from=api-builder /app/drizzle.config.ts ./drizzle.config.ts
COPY --from=api-builder /app/src/env.ts ./src/env.ts

# Built SPA, served by the API server via STATIC_ROOT
COPY --from=web-builder /web/dist ./public
ENV STATIC_ROOT=/app/public

COPY itemize-graphql/docker/entrypoint.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/entrypoint.sh

RUN mkdir -p /app/data && chown -R nodejs:nodejs /app

USER nodejs

EXPOSE 4000

ENTRYPOINT ["/sbin/tini", "--", "/usr/local/bin/entrypoint.sh"]
CMD ["node", "dist/index.js"]
