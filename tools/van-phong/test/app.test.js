import test from 'node:test';
import assert from 'node:assert/strict';
import { createApp } from '../server.js';
import { interns, parseDrafts } from '../lib/interns.js';
import { toTask, notionStore } from '../lib/notion.js';
import { nextTask, progress } from '../lib/rules.js';
import { mockStore } from '../lib/mock.js';

async function serve(t, env = {}) {
  const server = createApp(env, { github: async () => null });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  t.after(() => server.close());
  const base = `http://127.0.0.1:${server.address().port}`;
  return async (path, body, headers = {}) => {
    const res = await fetch(base + path, body && {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', ...headers },
      body: JSON.stringify(body),
    });
    const data = res.headers.get('content-type').includes('json') ? await res.json() : await res.text();
    return { status: res.status, data, cookie: res.headers.get('set-cookie') };
  };
}

test('không giao task còn chờ phụ thuộc', async () => {
  const tasks = await mockStore().listTasks();
  assert.equal(nextTask('be', tasks).title, '[Mẫu] Nhặt manh mối');
  tasks[0].status = 'Doing';
  assert.equal(nextTask('be', tasks), null);
  assert.equal(progress(tasks)[0].percent, 0);
});

test('bảng, phiếu giao việc và cập nhật', async (t) => {
  const call = await serve(t);
  const board = (await call('/api/board')).data;
  assert.equal(board.demo, true);
  assert.equal(board.tasks.length, 6);
  const packet = await call('/api/packet', { roleId: 'be', taskId: '3' });
  assert.match(packet.data.text, /hm\/logic/);
  assert.equal((await call('/api/packet', { roleId: 'fe', taskId: '3' })).status, 400);
  assert.equal((await call('/api/task/update', { id: '6', status: 'Cần sửa' })).status, 400);
  assert.equal((await call('/api/task/update', { id: '6', status: 'Done' })).status, 200);
  assert.equal((await call('/api/board')).data.tasks[5].status, 'Done');
  assert.equal((await call('/api/intern', { job: 'tom-tat' })).status, 502);
  assert.equal((await call('/server.js')).status, 404);
});

test('có mật khẩu thì phải đăng nhập, sai nhiều bị chặn', async (t) => {
  const call = await serve(t, { DASHBOARD_PASSWORD: 'dung' });
  assert.equal((await call('/api/board')).status, 401);
  const ok = await call('/api/login', { password: 'dung' });
  assert.match(ok.cookie, /HttpOnly/);
  for (let i = 0; i < 5; i++) assert.equal((await call('/api/login', { password: 'sai' })).status, 401);
  assert.equal((await call('/api/login', { password: 'dung' })).status, 429);
});

test('nối Notion thật mà thiếu mật khẩu thì không chạy', () => {
  assert.throws(() => createApp({ NOTION_TOKEN: 'x', NOTION_DATA_SOURCE_ID: 'y' }), /DASHBOARD_PASSWORD/);
});

test('đọc thuộc tính Notion và không đọc trang ngoài bảng', async () => {
  const page = {
    id: 'p1', url: 'u',
    properties: {
      'Tên': { title: [{ plain_text: 'A' }] },
      'Trạng thái': { select: { name: 'Doing' } },
      'Phụ thuộc': { type: 'relation', relation: [{ id: 'p0' }] },
    },
  };
  assert.deepEqual(toTask(page).deps, ['p0']);
  const fetchImpl = async () => new Response(JSON.stringify({ results: [page], has_more: false }));
  const store = notionStore({ token: 't', dataSourceId: 'd', fetchImpl });
  assert.equal(await store.getTask('trang-khac'), null);
});

test('thực tập sinh đổi model khi hết lượt và lọc nháp sai', async () => {
  const used = [];
  const fetchImpl = async (url) => {
    used.push(url);
    if (used.length === 1) return new Response('{}', { status: 429 });
    return new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: 'xong' }] } }] }));
  };
  const staff = interns({ apiKey: 'k', models: ['a', 'b'], fetchImpl });
  assert.deepEqual(await staff.run('doc-loi', { input: 'lỗi' }), { model: 'b', text: 'xong' });
  const drafts = parseDrafts('[{"title":"A","category":"Logic"},{"title":"B","category":"Khác"}]');
  assert.equal(drafts.length, 1);
});
