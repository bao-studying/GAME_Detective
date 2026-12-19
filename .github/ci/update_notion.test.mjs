import test from 'node:test';
import assert from 'node:assert/strict';
import { nextStatus, parseCommits, run } from './update_notion.mjs';

const quiet = { log() {} };

test('tách mã task và cờ [xong] từ tin nhắn commit', () => {
  const m = parseCommits([
    'L1: cài Dialogic\n\nchi tiết',
    '[L1] sửa lỗi bật add-on [xong]',
    'D2 - viết lời thoại',
    'feat: không có mã',
    'chore: nhắc tới L9 giữa câu',
  ]);
  assert.deepEqual([...m.keys()], ['L1', 'D2']);
  assert.equal(m.get('L1').done, true);
  assert.equal(m.get('L1').subjects.length, 2);
  assert.equal(m.get('D2').done, false);
});

test('quy tắc chuyển trạng thái', () => {
  assert.equal(nextStatus({ current: 'To do', done: false, ciOk: true, hasResult: false }), 'Doing');
  assert.equal(nextStatus({ current: 'Doing', done: false, ciOk: true, hasResult: false }), null);
  assert.equal(nextStatus({ current: 'Doing', done: true, ciOk: true, hasResult: true }), 'Chờ tích hợp');
  assert.equal(nextStatus({ current: 'Doing', done: true, ciOk: false, hasResult: true }), null);
  assert.equal(nextStatus({ current: 'Doing', done: true, ciOk: true, hasResult: false }), null);
  assert.equal(nextStatus({ current: 'Cần sửa', done: false, ciOk: true, hasResult: false }), 'Doing');
  for (const s of ['Blocked', 'Chờ tích hợp', 'Done']) {
    assert.equal(nextStatus({ current: s, done: true, ciOk: true, hasResult: true }), null, s);
  }
});

function fakeNotion(tasks) {
  const calls = [];
  const fetchImpl = async (url, init) => {
    const path = url.replace('https://api.notion.com/v1', '');
    const body = init.body ? JSON.parse(init.body) : undefined;
    calls.push({ path, method: init.method, body });
    const json = (data) => ({ ok: true, status: 200, json: async () => data });
    if (path.endsWith('/query')) {
      const prefix = body.filter.title.starts_with;
      return json({ results: tasks.filter((t) => t.title.startsWith(prefix)).map((t) => t.page) });
    }
    return json({});
  };
  return { fetchImpl, calls };
}

const page = (id, status, result = '') => ({
  id,
  properties: {
    'Trạng thái': { select: { name: status } },
    'Kết quả': { rich_text: result ? [{ plain_text: result }] : [] },
  },
});
const env = { NOTION_TOKEN: 't', NOTION_DATA_SOURCE_ID: 'ds', BRANCH: 'hm/logic', SHA: 'abcdef123456', CI_OK: 'true', RUN_URL: 'https://x/run/1' };

test('push đầu tiên: To do thành Doing, ghi nhánh và dòng kiểm tra', async () => {
  const n = fakeNotion([{ title: 'L1. Cài thử Dialogic', page: page('p1', 'To do') }]);
  const r = await run(env, ['L1: bắt đầu'], n.fetchImpl, quiet);
  assert.deepEqual(r.updates, [{ code: 'L1', from: 'To do', to: 'Doing' }]);
  const patch = n.calls.find((c) => c.path === '/pages/p1');
  assert.equal(patch.body.properties['Trạng thái'].select.name, 'Doing');
  assert.equal(patch.body.properties['Nhánh Git'].rich_text[0].text.content, 'hm/logic');
  assert.ok(n.calls.some((c) => c.path === '/blocks/p1/children'));
});

test('[xong] + kiểm tra đạt + có Kết quả: sang Chờ tích hợp', async () => {
  const n = fakeNotion([{ title: 'L1. Cài thử Dialogic', page: page('p1', 'Doing', 'Đã cài, test ở scenes/dev') }]);
  const r = await run(env, ['L1: xong rồi [xong]'], n.fetchImpl, quiet);
  assert.equal(r.updates[0].to, 'Chờ tích hợp');
});

test('[xong] nhưng Kết quả trống hoặc kiểm tra không đạt: giữ Doing', async () => {
  const a = fakeNotion([{ title: 'L1. X', page: page('p1', 'Doing') }]);
  assert.equal((await run(env, ['L1: [xong]'], a.fetchImpl, quiet)).updates[0].to, 'Doing');
  const b = fakeNotion([{ title: 'L1. X', page: page('p1', 'Doing', 'ok') }]);
  assert.equal((await run({ ...env, CI_OK: 'false' }, ['L1: [xong]'], b.fetchImpl, quiet)).updates[0].to, 'Doing');
});

test('mã không khớp nhánh, task không tìm thấy hoặc trùng: không ghi gì', async () => {
  const n = fakeNotion([
    { title: 'G1. Gợi ý', page: page('g', 'To do') },
    { title: 'L2. A', page: page('a', 'To do') },
    { title: 'L2. B', page: page('b', 'To do') },
  ]);
  const r = await run(env, ['G1: sai nhánh', 'L9: không có', 'L2: trùng'], n.fetchImpl, quiet);
  assert.deepEqual(r.updates, []);
  assert.equal(n.calls.filter((c) => c.method === 'PATCH').length, 0);
});

test('thiếu token thì bỏ qua, không gọi mạng', async () => {
  const n = fakeNotion([]);
  const r = await run({ ...env, NOTION_TOKEN: '' }, ['L1: x'], n.fetchImpl, quiet);
  assert.equal(r.skipped, true);
  assert.equal(n.calls.length, 0);
});
