# Déploiement ENSPY en une commande

## Installation initiale

Sur un VPS Ubuntu 22.04+ ou Debian 12+ avec accès root :

```bash
curl -fsSL https://raw.githubusercontent.com/abesskamer237/ENSPY_Server_v2.1.2_FIXED/main/deploy.sh | sudo bash
```

Le script :
- installe Docker s'il manque ;
- clone le dépôt `main` dans `/opt/enspy` ;
- génère `POSTGRES_PASSWORD` et `JWT_SECRET` si `.env` n'existe pas ;
- construit l'API ;
- initialise PostgreSQL ;
- démarre API + Nginx ;
- vérifie `/api/healthz`.

## Mise à jour

```bash
curl -fsSL https://raw.githubusercontent.com/abesskamer237/ENSPY_Server_v2.1.2_FIXED/main/update.sh | sudo bash
```

La mise à jour sauvegarde d'abord PostgreSQL dans `/opt/enspy/backups/`, puis fait un `git pull --ff-only`, reconstruit l'API et vérifie le healthcheck.

## Important

- Le script ne met jamais `.env` dans GitHub.
- Le port API `8080` reste lié à `127.0.0.1` ; seul Nginx est exposé sur le port 80.
- Activez HTTPS avant de mettre l'application Android en production.
- Changez le mot de passe administrateur initial `admin123` immédiatement après le premier déploiement.
