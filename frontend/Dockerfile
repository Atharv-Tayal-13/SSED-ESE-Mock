FROM node:22.14.0-alpine3.21 AS build

WORKDIR /app
COPY package.json ./
RUN npm install

ARG APP_VERSION=1.0.0
ENV VITE_APP_VERSION=${APP_VERSION}
COPY index.html vite.config.js ./
COPY src ./src
RUN npm run build

FROM nginx:1.27.4-alpine

ARG APP_VERSION=1.0.0
LABEL org.opencontainers.image.title="ssed-frontend" \
      org.opencontainers.image.version="${APP_VERSION}"

# BACKEND_UPSTREAM is rendered into the Nginx config at container start
# (backend:3000 on Docker networks, the backend Service DNS name on Kubernetes)
ENV BACKEND_UPSTREAM=backend:3000 \
    NGINX_ENTRYPOINT_LOCAL_RESOLVERS=1

RUN rm -f /etc/nginx/conf.d/default.conf
COPY nginx.conf /etc/nginx/templates/default.conf.template
COPY --from=build /app/dist /usr/share/nginx/html

EXPOSE 80

HEALTHCHECK --interval=15s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -qO- http://127.0.0.1/ >/dev/null || exit 1
