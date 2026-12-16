import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { auth } from './lib/auth.js';
import { githubStatus } from './lib/github.js';
import { interns, JOBS, DEFAULT_MODELS } from './lib/interns.js';
import { mockStore } from './lib/mock.js';
import { notionStore } from './lib/notion.js';
import { coordinatorPacket, rolePacket, COORDINATOR_MODES } from './lib/packet.js';
import { CATEGORIES, ROLES, STATUSES, nextTask, progress, unmetDeps } from './lib/rules.js';

const FILES = {
  '/': ['index.html', 'text/html'],
  '/app.js': ['app.js', 'text/javascript'],
  '/office.js': ['office.js', 'text/javascript'],
  '/style.css': ['style.css', 'text/css'],
};

const fail = (status, message) => Object.assign(new Error(message), { status });

async function readJson(req) {
  if (!req.headers['content-type']?.startsWith('application/json')) throw fail(415, 'Cần JSON');
  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    if ((size += chunk.length) > 200_000) throw fail(413, 'Nội dung quá dài');
    chunks.push(chunk);
  }
  try {
    return JSON.parse(Buffer.concat(chunks).toString() || '{}');
  } catch {
    throw fail(400, 'JSON hỏng');
  }
}

export function createApp(env = process.env, deps = {}) {
  const live = Boolean(env.NOTION_TOKEN);
  if (live && !env.NOTION_DATA_SOURCE_ID) throw new Error('Thiếu NOTION_DATA_SOURCE_ID');
  if (live && !env.DASHBOARD_PASSWORD) throw new Error('Có NOTION_TOKEN thì phải đặt DASHBOARD_PASSWORD');

  const repo = env.GITHUB_REPO || 'bao-studying/GAME_Detective';
  const store = deps.store ?? (live ? notionStore({ token: env.NOTION_TOKEN, dataSourceId: env.NOTION_DATA_SOURCE_ID }) : mockStore());
  const staff = deps.interns ?? interns({
    apiKey: env.GEMINI_API_KEY,
    models: env.GEMINI_MODELS ? env.GEMINI_MODELS.split(',').map((s) => s.trim()) : DEFAULT_MODELS,
  });
  const github = deps.github ?? githubStatus({ repo, token: env.GITHUB_TOKEN });
  const gate = auth(env.DASHBOARD_PASSWORD);

  let cache = { at: 0, tasks: null };
  async function tasks() {
    if (!cache.tasks || Date.now() - cache.at > 20000) cache = { at: Date.now(), tasks: await store.listTasks() };
    return cache.tasks;
  }
  const task = async (id) => (await store.getTask(String(id))) ?? Promise.reject(fail(404, 'Không thấy task'));

  const routes = {
    'GET /api/board': async () => {
      const list = await tasks();
      return {
        demo: store.demo,
        interns: staff.ready,
        statuses: STATUSES,
        categories: CATEGORIES,
        tasks: list.map((t) => ({ ...t, content: undefined, waiting: unmetDeps(t, list).map((d) => d.title) })),
        roles: ROLES.map((r) => ({ ...r, taskId: nextTask(r.id, list)?.id ?? null })),
        progress: progress(list),
      };
    },
    'GET /api/github': () => github(),
    'GET /api/task': (_body, url) => task(url.searchParams.get('id')),
    'POST /api/packet': async ({ roleId, taskId, mode, note }) => {
      if (roleId === 'dp') {
        if (!Object.hasOwn(COORDINATOR_MODES, mode)) throw fail(400, 'Chế độ không hợp lệ');
        return { text: coordinatorPacket(mode, { repo }) };
      }
      const role = ROLES.find((r) => r.id === roleId);
      if (!role) throw fail(400, 'Vai không hợp lệ');
      const item = await task(taskId);
      if (item.category !== role.category) throw fail(400, `Task này thuộc hạng mục ${item.category}`);
      return { text: rolePacket(roleId, item, await tasks(), { repo, note }) };
    },
    'POST /api/intern': async ({ job, taskId, input }) => {
      if (!Object.hasOwn(JOBS, job)) throw fail(400, 'Việc không hợp lệ');
      const context = { input: String(input ?? '') };
      if (JOBS[job].needs === 'task') context.task = await task(taskId);
      if (JOBS[job].needs === 'tasks') context.tasks = await tasks();
      if (JOBS[job].needs === 'input' && !context.input.trim()) throw fail(400, 'Chưa nhập nội dung');
      return staff.run(job, context);
    },
    'POST /api/task/update': async ({ id, status, feedback }) => {
      if (status !== undefined && !STATUSES.includes(status)) throw fail(400, 'Trạng thái không hợp lệ');
      if (status === 'Cần sửa' && !String(feedback ?? '').trim()) throw fail(400, 'Cần sửa thì phải ghi Phản hồi');
      await task(id);
      await store.updateTask(String(id), { status, feedback: feedback === undefined ? undefined : String(feedback) });
      cache.tasks = null;
      return { ok: true };
    },
    'POST /api/task/create': async ({ title, category, content }) => {
      if (!String(title ?? '').trim() || !CATEGORIES.includes(category)) throw fail(400, 'Cần tên và hạng mục hợp lệ');
      await store.createTask({ title: String(title), category, content: String(content ?? '') });
      cache.tasks = null;
      return { ok: true };
    },
  };

  return createServer(async (req, res) => {
    const send = (status, body, type = 'application/json', headers = {}) => {
      res.writeHead(status, {
        'Content-Type': `${type}; charset=utf-8`,
        'Cache-Control': 'no-store',
        'X-Content-Type-Options': 'nosniff',
        'X-Frame-Options': 'DENY',
        'Content-Security-Policy': "default-src 'self'",
        ...headers,
      });
      res.end(type === 'application/json' ? JSON.stringify(body) : body);
    };
    try {
      const url = new URL(req.url, 'http://localhost');
      if (url.pathname === '/ping') return send(200, 'pong', 'text/plain');
      if (req.method === 'GET' && Object.hasOwn(FILES, url.pathname)) {
        const [file, type] = FILES[url.pathname];
        return send(200, await readFile(new URL(`./public/${file}`, import.meta.url)), type);
      }
      if (req.method === 'POST' && url.pathname === '/api/login') {
        const { password } = await readJson(req);
        // Render nối IP thật vào cuối X-Forwarded-For.
        const ip = req.headers['x-forwarded-for']?.split(',').at(-1).trim() ?? req.socket.remoteAddress;
        const cookie = gate.enabled ? gate.login(password, ip, req.headers['x-forwarded-proto'] === 'https') : '';
        if (cookie === null) return send(401, { error: 'Sai mật khẩu' });
        return send(200, { ok: true }, 'application/json', cookie ? { 'Set-Cookie': cookie } : {});
      }
      const route = routes[`${req.method} ${url.pathname}`];
      if (!route) return send(404, { error: 'Không có' });
      if (!gate.check(req.headers.cookie)) return send(401, { error: 'Chưa đăng nhập' });
      const body = req.method === 'POST' ? await readJson(req) : {};
      return send(200, await route(body, url));
    } catch (err) {
      if (!err.status) console.error(err.message);
      return send(err.status ?? 502, { error: err.message });
    }
  });
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const port = process.env.PORT || 10000;
  // Không có mật khẩu (chạy thử) thì chỉ nghe trên máy này.
  const host = process.env.DASHBOARD_PASSWORD ? '0.0.0.0' : '127.0.0.1';
  createApp().listen(port, host, () => console.log(`Văn phòng mở tại http://localhost:${port}`));
}
