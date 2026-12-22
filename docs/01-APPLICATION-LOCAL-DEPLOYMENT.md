# 01 – Application Local Deployment

## 1. Objective

Build and run the Goal Tracker application locally using Docker Compose before deploying it to Azure Kubernetes Service (AKS).

This provides a working application foundation for the Azure DevOps CI/CD and GitOps implementation.

## 2. Application Architecture

The application consists of three components:

| Component | Technology | Port |
|---|---|---:|
| Frontend | Node.js 18, Express | 3000 |
| Backend | Go 1.23, Gin | 8080 |
| Database | PostgreSQL 15 | 5432 (internal) |

The frontend communicates with the Go backend, which connects to PostgreSQL for data persistence.

## 3. Repository Structure

```text
application/
└── goal-tracker/
    ├── frontend/
    │   ├── Dockerfile
    │   ├── package.json
    │   ├── package-lock.json
    │   ├── server.js
    │   └── public/
    │       └── index.html
    │
    ├── backend/
    │   ├── Dockerfile
    │   ├── go.mod
    │   ├── go.sum
    │   └── main.go
    │
    └── docker-local-deployment/
        ├── docker-compose.yml
        └── database/
            └── init.sql
```

## 4. Frontend

The frontend uses Node.js 18 and Express.

Important files:

- `server.js` – Express application server.
- `public/index.html` – frontend interface.
- `package.json` – application dependencies and scripts.
- `package-lock.json` – dependency lock file.
- `Dockerfile` – container build instructions.

The frontend exposes port 3000.

Compose configuration:
- `PORT=3000`
- `BACKEND_URL=http://backend:8080`
- Bind mount: `../frontend:/app`
- Separate anonymous volume: `/app/node_modules`
- Depends on the backend service.
- Restart policy: `unless-stopped`.

## 5. Backend

The backend is implemented in Go 1.23 using the Gin framework.

Important files:

- `main.go` – backend application implementation.
- `go.mod` – Go module dependencies.
- `go.sum` – dependency checksums.
- `Dockerfile` – backend container build instructions.

The backend exposes port 8080.

Compose database environment configuration:

| Variable | Value |
|---|---|
| DB_USERNAME | postgres |
| DB_PASSWORD | postgres |
| DB_HOST | postgres |
| DB_PORT | 5432 |
| DB_NAME | goalsdb |
| SSL | disable |
| PORT | 8080 |

The backend depends on PostgreSQL being healthy before starting.

It also includes Prometheus instrumentation, including `http_requests_total`, `add_goal_requests_total` and `remove_goal_requests_total`.

## 6. PostgreSQL Database

The local deployment uses the official PostgreSQL 15 image.

Database configuration:

| Setting | Value |
|---|---|
| Container name | goal-tracker-db |
| Database | goalsdb |
| Username | postgres |
| Password | postgres |
| Internal port | 5432 |

### Database health check

```yaml
healthcheck:
  test: ["CMD-SHELL", "pg_isready -U postgres -d goalsdb"]
  interval: 5s
  timeout: 5s
  retries: 10
```

Docker Compose uses this health check to determine when PostgreSQL is ready. The backend waits for the database's healthy status.

### Database initialization

Initialization SQL:

`docker-local-deployment/database/init.sql`

It is mounted into:

`/docker-entrypoint-initdb.d/init.sql`

The official PostgreSQL image executes initialization scripts when initializing a new database data directory.

### Database persistence

```yaml
volumes:
  - postgres-data:/var/lib/postgresql/data
```

A named Docker volume called `postgres-data` stores PostgreSQL data outside the container's writable filesystem.

This helps retain database data when the database container is recreated.

## 7. Docker Networking

Compose creates a bridge network:

```yaml
networks:
  goal-tracker-network:
    driver: bridge
```

All three services join this network.

Containers communicate using their Compose service names:

- Frontend connects to `backend:8080`.
- Backend connects to `postgres:5432`.

This avoids hardcoding container IP addresses.

## 8. Docker Image Design

Both frontend and backend use multi-stage Docker builds.

The runtime images use Distroless images to reduce the runtime image footprint and avoid unnecessary packages.

The exact build stages, base image versions and build commands are defined in the respective Dockerfiles.

## 9. Local Deployment

Open PowerShell from the project root.

Navigate to the Compose directory:

```powershell
cd application/goal-tracker/docker-local-deployment
```

Build and start the application:

```powershell
docker compose up -d --build
```

Check running containers:

```powershell
docker compose ps
```

View logs:

```powershell
docker compose logs
```

View individual service logs:

```powershell
docker compose logs frontend
docker compose logs backend
docker compose logs postgres
```

Stop the local deployment:

```powershell
docker compose down
```

**Important:** `docker compose down` does not remove named volumes by default. Avoid `docker compose down -v` when you need to preserve PostgreSQL data.

## 10. Persistence Validation

The local deployment included PostgreSQL persistence verification.

The objective was to confirm that application data remained available across container restarts, using the configured `postgres-data` named volume.

The exact test sequence and output should be added from the original verification evidence.

## 11. Important Learning Points

- Docker packages applications and their runtime dependencies.
- Docker Compose runs multiple related containers together.
- Compose service names provide internal DNS-based communication.
- PostgreSQL health checks help control startup dependencies.
- Named volumes preserve database data across ordinary container recreation.
- Bind mounts are useful for local development.
- Multi-stage Docker builds separate build-time dependencies from runtime requirements.
- Distroless images reduce unnecessary runtime components.

## 12. Security Considerations

The Compose file uses simple local-development credentials:

- Username: `postgres`
- Password: `postgres`

These are local development settings and must not be reused as production credentials.

The backend disables PostgreSQL SSL using `SSL=disable` for this local setup. Production database connectivity requires an appropriately secured configuration.

## 13. Interview Explanation

"We first validated the Goal Tracker application locally using Docker Compose. It contains a Node.js frontend, Go backend and PostgreSQL database. We configured a dedicated bridge network so services communicate through service names. PostgreSQL uses a health check, and a named volume preserves database data. We containerized the frontend and backend using multi-stage Docker builds with Distroless runtime images before moving towards Kubernetes deployment on AKS."

## 14. Completion Status

- [x] Application source structure established.
- [x] Frontend and backend Dockerfiles created.
- [x] Docker Compose local deployment configured.
- [x] PostgreSQL 15 configured.
- [x] Database initialization script mounted.
- [x] PostgreSQL health check configured.
- [x] Dedicated bridge network configured.
- [x] Persistent database volume configured.
- [x] Local application deployment completed.
- [x] Database persistence verification completed.

## 15. Evidence to Preserve

- Frontend Dockerfile.
- Backend Dockerfile.
- Docker Compose YAML.
- PostgreSQL initialization SQL.
- Container status and application verification.
- Database persistence test.

**Next document:** `02-TERRAFORM-INFRASTRUCTURE.md` – Terraform modules, Azure remote state, authentication, Plan and Apply pipelines, and troubleshooting.