# Compatibilité ENSPY Android v2.1.3

## Verdict

Le contrat principal Android ↔ API est compatible.

### Routes utilisées par Android et présentes côté serveur

- `POST /api/auth/login`
- `POST /api/auth/register`
- `GET /api/levels`
- `GET /api/levels/:levelId/filieres`
- `GET /api/documents`
- `GET /api/documents/recent`
- `GET /api/documents/files/:filename`
- `GET /api/forum/posts`
- `POST /api/forum/posts`
- `POST /api/forum/posts/:id/vote`
- `GET /api/events/upcoming`
- `GET /api/healthz`

## Correction appliquée

L'application Android envoie `docType=exam` pour le filtre **Examens**, tandis que le modèle serveur stocke `epreuve`.

Le serveur accepte désormais `exam` comme alias de `epreuve` pour `GET /api/documents`, sans modifier les valeurs stockées en base.

## Formats

Les réponses serveur exposent les champs consommés par Android :
- documents : `subjectName`, `levelName`, `filiereName`, `fileUrl`, `docType`
- forum : `authorName`, `subjectName`, `answerCount`, `votes`
- agenda : `startDate`, `eventType`, `location`
- auth : `token` + `user`

## À tester sur le VPS

Après déploiement :
1. `GET /api/healthz`
2. `GET /api/levels`
3. `GET /api/documents`
4. `GET /api/documents?docType=exam`
5. `GET /api/forum/posts`
6. `GET /api/events/upcoming`
7. inscription puis connexion depuis Android

Le test réseau réel ne peut pas être certifié à partir d'une archive seule : il nécessite un serveur déployé et joignable.
