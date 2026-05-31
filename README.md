# School Arts Management System

Manage school arts programs: add teachers and students, mark selected students, and print data.

**Stack:** React 17 frontend · Express API · MongoDB (`VcsArts` database)

---

## Prerequisites

| Tool | Version |
|------|---------|
| [Node.js](https://nodejs.org/) | 16.x or 18.x LTS recommended (22 works after `npm install` in backend) |
| [MongoDB](https://www.mongodb.com/try/download/community) | 4.x or 5.x (local or [MongoDB Atlas](https://www.mongodb.com/atlas)) |

---

## Local development

### 1. Start MongoDB

Ensure MongoDB is running on `localhost:27017` (default), or set `MONGODB_URL` in `backend/.env` (copy from `backend/.env.example`).

### 2. Backend (port 9000)

```bash
cd backend
npm install
npm run start:prod
```

You should see `db Connected` when MongoDB is reachable.

### 3. Frontend (port 3000)

```bash
cd frontend
npm install
npm start
```

Open [http://localhost:3000](http://localhost:3000). API calls are proxied to the backend via `package.json` → `"proxy": "http://localhost:9000/"`.

### Default login

| Role | Email | Password |
|------|-------|----------|
| Admin | `admin@vcs` | `admin` |

Teachers use credentials stored in the `teacher` collection (passwords are bcrypt-hashed on create).

---

## Production hosting

### Option A — Single server (simplest)

Serve the React build from the same Express app so `/api` and `/image` share one origin.

1. Build the frontend:

   ```bash
   cd frontend
   npm install
   npm run build
   ```

2. Copy `frontend/build` to `backend/public/app` (or add static middleware in `app.js` pointing at `../frontend/build`).

3. Set environment variables on the server (`backend/.env`):

   ```env
   MONGODB_URL=mongodb+srv://user:pass@cluster.mongodb.net
   MONGODB_DB=VcsArts
   PORT=9000
   NODE_ENV=production
   ```

4. Run the API:

   ```bash
   cd backend
   npm install --production
   npm run start:prod
   ```

5. Use **PM2** or **systemd** to keep the process alive, and put **Nginx** or **Caddy** in front with HTTPS.

> **Note:** Several UI components load student photos from `http://localhost:9000/image/...`. For production on another host, either serve frontend and API on the same domain (recommended) or update those image URLs to your public API base URL.

### Option B — Split frontend + API

| Service | Host example |
|---------|----------------|
| React static (Netlify, Vercel, S3+CloudFront) | `https://arts.school.edu` |
| Express API (Railway, Render, VPS) | `https://api.arts.school.edu` |

1. Deploy backend with `MONGODB_URL`, `PORT`, and open port 9000 (or your `PORT`).
2. Build frontend with API base URL — either configure CRA `proxy` only works in dev, so for production you need a reverse proxy or code/env pointing to the API host.
3. Enable **CORS** is already enabled in `app.js` (`cors()`).
4. Point `MONGODB_URL` to MongoDB Atlas for a managed database.

### MongoDB Atlas (cloud DB)

1. Create a free cluster at [mongodb.com/atlas](https://www.mongodb.com/atlas).
2. Create database user and allow your server IP (or `0.0.0.0/0` for testing).
3. Copy the connection string into `MONGODB_URL` in `backend/.env`.

### Process manager (PM2 example)

```bash
npm install -g pm2
cd backend
pm2 start bin/www --name arts-api
pm2 save
pm2 startup
```

---

## Project structure

```
├── backend/          Express API, MongoDB, uploaded images in public/image/
├── frontend/         Create React App UI
└── README.md
```

### API routes

| Prefix | Purpose |
|--------|---------|
| `POST /api` | Login |
| `/api/student/*` | Students CRUD, selection, categories |
| `/api/teacher/*` | Teachers CRUD |

Static uploads: `GET /image/<filename>` (from `backend/public/image/`).

---

## Ubuntu server (one-command deploy)

On your Ubuntu VM, clone or copy this project, then run:

```bash
chmod +x scripts/ubuntu-deploy.sh
sudo ./scripts/ubuntu-deploy.sh
```

This script will:

- Install **MongoDB 7** and **Node.js 18**
- Copy the app to `/opt/school-arts-management-system`
- Run `npm install`, build the React frontend, and patch image URLs for production
- Register **`arts-backend`** systemd service (starts on boot, restarts on failure)

Open `http://<your-server-ip>:9000` (allow port 9000 in your cloud firewall/security group).

| Command | Purpose |
|---------|---------|
| `sudo systemctl status arts-backend` | Check service |
| `sudo journalctl -u arts-backend -f` | View logs |
| `sudo systemctl restart arts-backend` | Restart app |

Optional variables:

```bash
sudo INSTALL_DIR=/home/ubuntu/app APP_PORT=8080 ./scripts/ubuntu-deploy.sh
sudo SKIP_MONGODB=1 ./scripts/ubuntu-deploy.sh   # if using MongoDB Atlas
```

To remove the service: `sudo ./scripts/ubuntu-uninstall.sh`

---

## Troubleshooting

| Issue | Fix |
|-------|-----|
| `bcrypt ... not a valid Win32 application` | Run `cd backend && npm install` on the target machine (rebuilds native module). |
| `MongoServerSelectionError` | Start MongoDB locally or set `MONGODB_URL` to Atlas. |
| `nodemon` not found | Use `npm run start:prod` or run `npm install` in `backend`. |
| Student photos broken on Windows | Fixed: uploads now use `req.file.filename` (cross-platform). |
| Frontend build on Node 22 | Build succeeded with current `react-scripts`; use Node 18 LTS if you hit OpenSSL errors. |
