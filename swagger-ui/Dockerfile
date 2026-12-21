# Étape 1 : récupère les fichiers de Swagger UI (paquet npm swagger-ui-dist)
FROM node:22-alpine AS build
WORKDIR /app
RUN npm init -y >/dev/null && npm install --no-audit --no-fund swagger-ui-dist

# Étape 2 : nginx sert la page et relaie tout le reste vers la web gateway (même origine, donc pas de CORS)
FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/node_modules/swagger-ui-dist/swagger-ui.css /app/node_modules/swagger-ui-dist/swagger-ui-bundle.js /app/node_modules/swagger-ui-dist/swagger-ui-standalone-preset.js /usr/share/nginx/html/swagger-ui/
COPY index.html /usr/share/nginx/html/index.html
