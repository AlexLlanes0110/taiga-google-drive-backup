# MVP 3 - Dockerization

## Goal

Provide a Dockerized backup runner to make this project easier to replicate across Taiga environments.

## Option A: Docker socket

Mount Docker socket and run `docker exec`.

```text
backup container
   |
   | /var/run/docker.sock
   v
Docker host
   |
   | docker exec
   v
PostgreSQL container
```

### Pros

- Similar to MVP 1.
- Does not require exposing PostgreSQL over the Docker network.

### Cons

- Mounting `/var/run/docker.sock` gives high privileges to the container.

## Option B: Docker network

Run the backup container in the same Docker network as Taiga and connect directly to PostgreSQL.

```text
backup container
   |
   | pg_dump -h postgres
   v
PostgreSQL container
```

### Pros

- More portable.
- Avoids Docker socket.
- Cleaner Docker Compose model.

### Cons

- Requires PostgreSQL credentials to be provided securely.

## Recommended direction

Use Option B as the main Dockerization path.

Keep Option A only as a fallback.
