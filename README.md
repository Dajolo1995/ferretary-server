# Ferretary Server

A REST API for a hardware store, built with Node.js and Express.

This is a **learning project**. We build it step by step, and each step is documented below so you can follow along and understand *why* things are done, not just *what* is done.

---

## Prerequisites

Install these tools before you start:

- **Node.js 22**: the JavaScript runtime that runs our server. Check with `node -v`.
- **Docker Desktop**: runs the API and the database in containers. Check with `docker -v` and `docker compose version`.
- **Git**: version control. Check with `git --version`.

---

## What we have done so far

### 1. Create the project: `npm init -y`

```bash
npm init -y
```

This creates a `package.json` file. The `-y` flag accepts all the default answers.

`package.json` describes the project:

- **name, version, description**: basic information about the project.
- **scripts**: shortcuts for commands you run often (for example `npm run dev`).
- **dependencies / devDependencies**: the packages the project needs.

We also set `"type": "commonjs"`, which means we use `require(...)` and `module.exports` to share code between files.

### 2. Install packages: `express` and `nodemon`

```bash
npm i express
npm i -D nodemon
```

- **express** is a web framework. It makes it easy to create routes like `GET /health`.
- **nodemon** restarts the server automatically every time you save a file.

What is the difference between the two kinds of packages?

| Type | Command | When is it used? | Example |
|------|---------|------------------|---------|
| `dependencies` | `npm i <pkg>` | The app needs it to **run**, also in production. | `express` |
| `devDependencies` | `npm i -D <pkg>` | Only needed while **developing**. | `nodemon` |

npm also creates:

- `node_modules/`: the folder where the packages are installed. Never edit it by hand and never commit it.
- `package-lock.json`: records the exact version of every installed package, so everyone gets the same versions.

### 3. The `dev` script and nodemon

In `package.json`:

```json
"scripts": {
  "dev": "nodemon src/index.js"
}
```

Now you can start the server with:

```bash
npm run dev
```

Without nodemon you would have to stop the server (`Ctrl + C`) and start it again after every change. nodemon watches your files and restarts the server for you.

### 4. A basic server with `GET /health`

`src/index.js` starts an Express server:

```js
const express = require('express');

const app = express();
const PORT = process.env.PORT || 3000;

// Health check to verify the server is running
app.get('/health', (req, res) => {
  res.json({ status: 'ok' });
});

app.listen(PORT, () => {
  console.log(`Server running on http://localhost:${PORT}`);
});
```

- A **health check** is a simple endpoint that answers "I'm alive". It is useful to quickly check that the server is running.
- `process.env.PORT || 3000` reads the port from an environment variable. If the variable does not exist, the server uses `3000`.

### 5. Dockerize the project

Docker runs our app inside **containers**: small, isolated environments that already include everything the app needs. Everyone on the team gets the same environment, no matter which operating system they use.

#### The `Dockerfile`

The `Dockerfile` is a recipe to build the **image** for our API:

```dockerfile
FROM node:22-alpine
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
EXPOSE 3000
CMD ["npm", "run", "dev:docker"]
```

Step by step:

1. `FROM node:22-alpine`: start from a small Linux image that already has Node 22.
2. `WORKDIR /app`: the folder inside the container where our code lives.
3. `COPY package*.json ./` (copies `package.json` and `package-lock.json`) and then `RUN npm ci`: install the dependencies **before** copying the code. Docker caches each step (called a *layer*). If you only change your code, Docker reuses the cached `npm ci` layer, so builds are much faster.
4. `COPY . .`: copy the rest of the project.
5. `EXPOSE 3000`: documents that the app listens on port 3000.
6. `CMD ["npm", "run", "dev:docker"]`: the command that runs when the container starts.

`npm ci` is like `npm install`, but it installs exactly what is in `package-lock.json`. It is the recommended choice for automated environments like Docker.

The `dev:docker` script is:

```json
"dev:docker": "nodemon --legacy-watch src/index.js"
```

`--legacy-watch` makes nodemon check files for changes every so often (*polling*). With Docker on Windows and macOS, the normal file-change events often do not reach the container, so without this flag hot reload would not work.

#### `docker-compose.yml`

Docker Compose starts **several containers together** with one command. We have two services:

- **`db`**: a PostgreSQL 17 database.
  - The user, password and database name come from the `.env` file.
  - Inside Docker, Postgres listens on port `5432`. It is published on your computer as port `5433` (`"5433:5432"`), so it does not clash with another Postgres already using `5432`. To connect from your computer, use `localhost:5433`.
  - The named volume `pgdata` stores the data, so it is not lost when the container stops.
- **`api`**: our Express server, built from the `Dockerfile`.
  - Port `3000` is published, so you can open `http://localhost:3000`.
  - `env_file: .env` passes all the variables from `.env` to the container.

**Why is the database host `db` and not `localhost`?**
Inside a container, `localhost` means *the container itself*. The database runs in a **different** container. Docker Compose creates a network where each service can reach the others by **service name**, so the API connects to the database at `db:5432`:

```
DATABASE_URL=postgresql://ferretary:ferretary_password@db:5432/ferretary_db
```

**What is the healthcheck for?**
A container can be "started" before PostgreSQL is ready to accept connections. The healthcheck runs `pg_isready` every few seconds. With this in the `api` service:

```yaml
depends_on:
  db:
    condition: service_healthy
```

the API only starts once the database is really ready.

**Why the anonymous `node_modules` volume?**
The `api` service has two volumes:

```yaml
volumes:
  - .:/app
  - /app/node_modules
```

- `.:/app` is a **bind mount**: it connects your project folder to `/app` inside the container. When you save a file, the container sees the change right away and nodemon reloads.
- But that bind mount would also replace the `node_modules` that `npm ci` installed inside the image with your local `node_modules` (or with nothing). Some packages are built for a specific operating system, so your local ones may not work in Linux.
- `/app/node_modules` is an **anonymous volume** that "protects" that folder, so the container keeps its own `node_modules`.

### 6. Environment and ignore files

- **`.env`**: your real configuration (ports, passwords, connection URLs). It is **not** committed to Git, because it can contain secrets.
- **`.env.example`**: a template with the same variable names and fake example values. It **is** committed, so new developers know which variables they need.
- **`.gitignore`**: files and folders Git must ignore: `node_modules/`, `.env`, logs, build output, OS files and editor folders.
- **`.dockerignore`**: files Docker must **not** copy into the image (`node_modules`, `.git`, `.env`, and others). This keeps the image small, makes builds faster and keeps secrets out of the image.

---

## How to run

1. Create your `.env` file from the template:

   ```bash
   cp .env.example .env
   ```

2. Build and start the containers:

   ```bash
   docker compose up --build
   ```

3. Open in your browser:

   ```
   http://localhost:3000/health
   ```

   You should see:

   ```json
   { "status": "ok" }
   ```

> Tip: add `-d` (`docker compose up --build -d`) to run the containers in the background.

---

## Useful commands

| What | Command |
|------|---------|
| See the logs of all services | `docker compose logs -f` |
| See the logs of the API only | `docker compose logs -f api` |
| See the status of the containers | `docker compose ps` |
| Stop the containers | `docker compose down` |
| Stop and **delete the database data** | `docker compose down -v` |
| Open a PostgreSQL console | `docker compose exec db psql -U <user> -d <db>` |

With the values from `.env.example`, the last command is:

```bash
docker compose exec db psql -U ferretary -d ferretary_db
```

Type `\q` to exit `psql`.

---

## Project structure

```
.
├── src/
│   └── index.js          # Express server
├── .dockerignore         # Files Docker does not copy into the image
├── .env                  # Your local variables (not in Git)
├── .env.example          # Template for .env (in Git)
├── .gitignore            # Files Git ignores
├── docker-compose.yml    # Runs the API and PostgreSQL together
├── Dockerfile            # Recipe to build the API image
├── package.json          # Project info, scripts and dependencies
├── package-lock.json     # Exact versions of the dependencies
└── README.md             # This file
```

---

## Next steps

- **Environment variables with `dotenv`**: load the `.env` file when running the server **outside** Docker (`npm run dev`).
- **Prisma**: connect the API to PostgreSQL with an ORM and create our first models (for example, products).
