# syntax=docker/dockerfile:1
FROM azifyapps.azurecr.io/base/node-build:22-azsec.1 AS base
ENV PNPM_HOME=/pnpm \
    PATH=/pnpm:$PATH \
    LEFTHOOK=0 \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0
RUN corepack enable
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./

FROM base AS build
RUN pnpm install --frozen-lockfile
COPY . .
RUN pnpm exec prisma generate && pnpm run build

FROM base AS prod-deps
COPY prisma ./prisma
RUN pnpm install --prod --frozen-lockfile \
  && pnpm exec prisma generate

FROM azifyapps.azurecr.io/base/node:22-azsec.1
ENV PORT=3000 \
    SWAGGER_DOCS_PATH=/tmp/swagger
COPY --chown=node:node package.json ./
COPY --chown=node:node prisma ./prisma
COPY --from=prod-deps --chown=node:node /app/node_modules ./node_modules
COPY --from=build --chown=node:node /app/dist ./dist
EXPOSE 3000
CMD ["node", "dist/main"]
