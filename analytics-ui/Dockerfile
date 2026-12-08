# Étape 1 : build de production Angular
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npx ng build

# Étape 2 : nginx sert l'application et relaie /api vers la web gateway (même origine, donc pas de CORS)
FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist/analytics-ui/browser /usr/share/nginx/html
