# Interface LABO (page statique, sans build) : nginx sert la page et relaie /labo-sil/ vers la web gateway (même origine, donc pas de CORS)
FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY index.html /usr/share/nginx/html/index.html
COPY pilotage.js /usr/share/nginx/html/pilotage.js
