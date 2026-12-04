# syntax=docker/dockerfile:1
ARG NODE_IMAGE=node:22.23.5-alpine3.24

FROM ${NODE_IMAGE} AS base
ENV PNPM_HOME=/pnpm \
    PATH=/pnpm:$PATH \
    LEFTHOOK=0 \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0
RUN apk add --no-cache openssl \
  && corepack enable
WORKDIR /app
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./

FROM base AS build
RUN pnpm install --frozen-lockfile
COPY . .
RUN pnpm exec prisma generate && pnpm run build

FROM base AS prod-deps
COPY prisma ./prisma
RUN pnpm install --prod --frozen-lockfile \
  && pnpm exec prisma generate

FROM ${NODE_IMAGE}
# npm, corepack and yarn are not used at runtime; dropping them removes the CVEs they bundle.
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack /opt/yarn-* \
    && rm -f /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack /usr/local/bin/yarn /usr/local/bin/yarnpkg
ENV NODE_ENV=production \
    NODE_USE_ENV_PROXY=1 \
    PORT=3000 \
    SWAGGER_DOCS_PATH=/tmp/swagger
WORKDIR /app
COPY --chown=node:node package.json ./
COPY --chown=node:node prisma ./prisma
COPY --from=prod-deps --chown=node:node /app/node_modules ./node_modules
COPY --from=build --chown=node:node /app/dist ./dist
USER node
EXPOSE 3000
CMD ["node", "dist/main"]
