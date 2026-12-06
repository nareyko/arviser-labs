# Lab MCP server with one harmless skill (MCP Skills extension). Not the product.
# Base pinned by digest (node:22-slim as present on the host on 2026-12-06);
# npm dependencies pinned by package-lock.json, installed without scripts.
FROM node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --ignore-scripts --omit=dev --no-audit --no-fund && npm cache clean --force
COPY --chmod=0644 server.mjs ./
COPY --chmod=0755 skills /skills
LABEL arviser.lab.role="mcp-skills" org.opencontainers.image.licenses="MIT"
USER node
CMD ["node", "server.mjs"]
