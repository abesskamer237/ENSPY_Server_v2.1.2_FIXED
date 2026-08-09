FROM node:22-alpine

WORKDIR /app

# L'API est déjà compilée dans dist/ et le bundle contient ses dépendances.
COPY dist/ ./dist/
COPY package.json ./

# Créer les dossiers utilisés par l'API.
RUN mkdir -p /app/logs /app/uploads

EXPOSE 8080

CMD ["node", "--enable-source-maps", "./dist/index.mjs"]
