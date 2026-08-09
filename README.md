# 🎓 ENSPY Platform — Guide de déploiement VPS

Tableau de bord admin + API backend pour l'École Nationale Supérieure Polytechnique de Yaoundé.

---

## Prérequis

- VPS Ubuntu 22.04+ / Debian 12+
- **Docker** & **Docker Compose v2** installés
- Port 80 ouvert dans le pare-feu. Le port 443 ne doit être ouvert qu'après configuration TLS.

Installation rapide de Docker :
```bash
curl -fsSL https://get.docker.com | sh
```

---

## 🚀 Déploiement en 5 minutes

### 1. Transférer les fichiers sur le VPS

```bash
scp -r enspy-deploy/ user@votre-vps:/opt/enspy
ssh user@votre-vps
cd /opt/enspy
```

### 2. Configurer les variables d'environnement

```bash
cp .env.example .env
nano .env
```

Remplissez **obligatoirement** :
- `POSTGRES_PASSWORD` — mot de passe fort pour la base de données
- `JWT_SECRET` — clé secrète (générez avec `openssl rand -hex 32`)
- `UPLOAD_DIR` — dossier persistant des documents (la valeur Docker recommandée est `/app/uploads`)

### 3. Démarrer les services

```bash
docker compose up -d
```

Le service `db-init` attend PostgreSQL, crée toutes les tables et charge les
données initiales avant de démarrer l'API. Il n'est donc pas nécessaire
d'exécuter une commande SQL manuellement lors d'une première installation.

Pour vérifier l'initialisation :

```bash
docker compose ps
docker compose logs db-init
```

En cas de modification de la migration ou du fichier `seed.sql`, relancez
explicitement l'initialisation :

```bash
docker compose run --rm db-init
docker compose restart api
```

### 4. Vérifier l'API

```bash
curl http://127.0.0.1/api/healthz
# Réponse attendue : {"status":"ok"}
```

### 5. Accéder au dashboard

Ouvrez **http://votre-ip-vps** dans votre navigateur.

**Connexion admin :**
- Email : `admin@enspy.cm`
- Mot de passe : `admin123` ← **Changez-le immédiatement** via la page Utilisateurs

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────┐
│              Nginx (:80)                │
│   /          → fichiers statiques       │
│   /api/      → proxy Node.js (:8080)    │
└────────────┬────────────────────────────┘
             │
    ┌────────▼────────┐   ┌──────────────────┐
    │  API Node.js    │──▶│  PostgreSQL 16   │
    │  Express + JWT  │   │  base : enspy    │
    └─────────────────┘   └──────────────────┘
```

| Service  | Port interne | Description                  |
|----------|-------------|------------------------------|
| nginx    | 80 / 443    | Reverse proxy + static files |
| api      | 8080        | API REST Express (interne, via Nginx) |
| postgres | 5432        | Base de données              |

---

## 📎 Téléversement réel de documents

La page **Documents** permet maintenant à un administrateur de sélectionner un fichier depuis son ordinateur ou son téléphone (PDF, documents Office, fichiers texte, CSV et images). Le fichier est envoyé à l’API, contrôlé (type et taille maximale de 50 Mo), puis enregistré dans le volume Docker `uploads_data` sur le VPS. Le lien créé dans la bibliothèque permet ensuite de l’ouvrir depuis l’application.

Le volume `uploads_data` est séparé de l’image Docker afin que les fichiers restent présents lors des mises à jour ou recréations du conteneur API. Pour vérifier son état :

```bash
docker compose ps
docker volume ls | grep uploads
```

Pour sauvegarder aussi les documents :

```bash
docker compose run --rm --no-deps -v "$PWD":/backup api sh -c 'tar czf /backup/uploads_$(date +%Y%m%d).tar.gz -C /app/uploads .'
```

## 🔒 HTTPS (à activer avant une mise en production publique)

### Avec Certbot / Let's Encrypt

```bash
# Installer certbot
apt install certbot python3-certbot-nginx -y

# Obtenir un certificat (remplacez par votre domaine)
certbot --nginx -d enspy.votredomaine.cm

# Renouvellement automatique
certbot renew --dry-run
```

Ensuite, mettez à jour `nginx.conf` avec votre nom de domaine et redémarrez :
```bash
docker compose restart nginx
```

---

## 🛠️ Commandes utiles

```bash
# Voir les logs en temps réel
docker compose logs -f api
docker compose logs -f nginx

# Redémarrer un service
docker compose restart api

# Arrêter tout
docker compose down

# Mettre à jour l'API (après modification du code)
docker compose build api
docker compose up -d api

# Accéder à la base de données
docker compose exec postgres psql -U enspy -d enspy

# Sauvegarder la base de données
docker compose exec postgres pg_dump -U enspy enspy > backup_$(date +%Y%m%d).sql
```

---

## 📋 Variables d'environnement

| Variable           | Description                        | Exemple                    |
|--------------------|------------------------------------|----------------------------|
| `POSTGRES_PASSWORD`| Mot de passe PostgreSQL            | `S3cr3tP@ssw0rd!`          |
| `JWT_SECRET`       | Clé secrète JWT (min. 32 chars)    | `openssl rand -hex 32`     |

Ne communiquez jamais le contenu de `.env` et ne réutilisez pas les valeurs
présentes dans `.env.example`.

## 📱 Connexion de l'application Android

L'émulateur Android utilise `http://10.0.2.2:8080` uniquement lorsque l'API
tourne sur le même ordinateur. Pour un téléphone réel ou une application
distribuée, recompilez l'application avec l'URL HTTPS publique du serveur :

```kotlin
buildConfigField("String", "API_BASE_URL", "\"https://votre-domaine.example\"")
```

L'URL doit être accessible depuis le téléphone. Le port `8080` ne doit pas
être exposé publiquement lorsque Nginx proxy l'API via `/api/`.

## Compatibilité Android

- Inscription et connexion : `POST /api/auth/register` et
  `POST /api/auth/login` sont disponibles.
- Les contributions envoyées par les anciennes versions Android sans
  `subjectId` utilisent automatiquement le premier sujet initialisé.
- Les nouvelles versions Android peuvent envoyer `subjectId` pour choisir la
  matière exacte.
- Pour éviter une filière incorrecte à l'inscription, utilisez une liste
  déroulante côté Android et envoyez l'identifiant de filière réel.

---

## 🗂️ Structure des fichiers

```
enspy-deploy/
├── docker-compose.yml   # Orchestration des services
├── nginx.conf           # Configuration reverse proxy
├── .env.example         # Template des variables d'env
├── seed.sql             # Données initiales (niveaux, filières, admin)
├── migrate.sh           # Initialisation manuelle hors Docker
├── README.md            # Ce fichier
├── api/
│   ├── Dockerfile       # Image Docker de l'API
│   ├── migrations/      # Schéma initial PostgreSQL
│   ├── dist/            # API compilée (Node.js ESM)
│   └── package.json
└── web/
    ├── index.html       # Dashboard admin (SPA React)
    └── assets/          # JS, CSS, images compilés
```

---

## 🆘 Dépannage

**La page ne s'affiche pas**
```bash
docker compose ps          # vérifier que tous les services sont "Up"
docker compose logs nginx  # voir les erreurs nginx
```

**Erreur de connexion à la base de données**
```bash
docker compose logs postgres  # vérifier que PostgreSQL a démarré
docker compose logs api       # vérifier l'erreur côté API
```

**Réinitialiser complètement la base**
```bash
docker compose down -v        # supprime les volumes (⚠️ perte de données)
docker compose up -d
```


### Correction v2.1.2 — compatibilité serveur
Cette archive corrige deux problèmes de déploiement du bundle précédent :
- Nginx accepte maintenant les uploads jusqu'à 50 Mo, comme l'API.
- Le port 443 n'est plus exposé tant qu'aucune configuration TLS n'est installée ; cela évite de présenter un port HTTPS qui servirait en réalité du HTTP.
- PostgreSQL et l'API disposent de healthchecks et les dépendances Docker attendent réellement que les services soient prêts.
- Le contrat Android v2.1.2 reste inchangé : `/api/auth/*`, `/api/levels`, `/api/levels/{id}/filieres`, `/api/documents`, `/api/documents/recent`, `/api/documents/files/*`, `/api/forum/posts*` et `/api/events/upcoming` sont conservés.


## Déploiement automatisé
Voir `README_ONE_COMMAND.md` pour l'installation et les mises à jour en une commande.
