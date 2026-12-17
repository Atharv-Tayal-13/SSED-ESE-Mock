FROM node:22.14.0-alpine3.21

WORKDIR /app
ENV NODE_ENV=production

# The project intentionally ships without a lockfile, so use npm install (not npm ci)
COPY package.json ./
RUN npm install --omit=dev && npm cache clean --force

COPY src ./src

USER node
EXPOSE 3000

HEALTHCHECK --interval=15s --timeout=5s --start-period=20s --retries=3 \
  CMD wget -qO- http://127.0.0.1:3000/health >/dev/null || exit 1

CMD ["node", "src/server.js"]
