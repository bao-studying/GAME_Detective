// Cập nhật task trong Notion sau khi một vai đẩy code lên nhánh hm/*.
// Quy ước: tin nhắn commit bắt đầu bằng mã task, ví dụ "L1: cài Dialogic" hoặc "[L1] cài Dialogic".
// Thêm "[xong]" vào tin nhắn khi vai báo xong việc.
// Không có NOTION_TOKEN thì bỏ qua, không làm hỏng workflow.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const API = 'https://api.notion.com/v1';
const VERSION = '2025-09-03';

// Mã task phải khớp nhánh của vai: D = Dữ liệu, L = Logic, G = Giao diện.
export const BRANCH_OF = { D: 'hm/du-lieu', L: 'hm/logic', G: 'hm/giao-dien' };

/** Tách các commit (mỗi phần tử là một tin nhắn) thành { mã task -> { done, subjects } }. */
export function parseCommits(messages) {
  const byCode = new Map();
  for (const message of messages) {
    const subject = message.split('\n')[0].trim();
    const m = subject.match(/^\[?\s*([DLG]\d+)\s*\]?\s*[:\-]?\s*/i);
    if (!m) continue;
    const code = m[1].toUpperCase();
    const entry = byCode.get(code) ?? { done: false, subjects: [] };
    entry.done ||= /\[\s*xong\s*\]/i.test(message);
    entry.subjects.push(subject.slice(m[0].length) || subject);
    byCode.set(code, entry);
  }
  return byCode;
}

/** Quyết định trạng thái mới. Trả về null nếu không đổi. */
export function nextStatus({ current, done, ciOk, hasResult }) {
  if (['Blocked', 'Chờ tích hợp', 'Done'].includes(current)) return null;
  if (done && ciOk && hasResult) return 'Chờ tích hợp';
  if (['To do', 'Cần sửa'].includes(current)) return 'Doing';
  return null;
}

const plain = (rich = []) => rich.map((r) => r.plain_text ?? r.text?.content ?? '').join('');

export async function run(env, messages, fetchImpl = fetch, log = console) {
  const { NOTION_TOKEN, NOTION_DATA_SOURCE_ID, BRANCH, SHA, CI_OK, RUN_URL } = env;
  const titleProp = env.NOTION_TITLE_PROP || 'Tên việc';
  if (!NOTION_TOKEN || !NOTION_DATA_SOURCE_ID) {
    log.log('Chưa cấu hình NOTION_TOKEN hoặc NOTION_DATA_SOURCE_ID: bỏ qua cập nhật Notion.');
    return { skipped: true, updates: [] };
  }
  const ciOk = CI_OK === 'true';
  const short = (SHA ?? '').slice(0, 7);

  async function call(path, method = 'GET', body) {
    const res = await fetchImpl(API + path, {
      method,
      headers: {
        Authorization: `Bearer ${NOTION_TOKEN}`,
        'Notion-Version': VERSION,
        'Content-Type': 'application/json',
      },
      body: body && JSON.stringify(body),
      signal: AbortSignal.timeout(20000),
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(`Notion ${res.status}: ${data.message ?? 'lỗi không rõ'}`);
    return data;
  }

  const updates = [];
  for (const [code, info] of parseCommits(messages)) {
    if (BRANCH_OF[code[0]] !== BRANCH) {
      log.log(`Bỏ qua ${code}: mã này thuộc nhánh ${BRANCH_OF[code[0]]}, không phải ${BRANCH}.`);
      continue;
    }
    const found = await call(`/data_sources/${NOTION_DATA_SOURCE_ID}/query`, 'POST', {
      filter: { property: titleProp, title: { starts_with: `${code}.` } },
      page_size: 2,
    });
    if (found.results.length !== 1) {
      log.log(`Bỏ qua ${code}: tìm thấy ${found.results.length} task (cần đúng 1, tên bắt đầu bằng "${code}.").`);
      continue;
    }
    const page = found.results[0];
    const props = page.properties;
    const current = props['Trạng thái']?.select?.name ?? 'To do';
    const hasResult = plain(props['Kết quả']?.rich_text).trim().length > 0;
    const status = nextStatus({ current, done: info.done, ciOk, hasResult });

    const properties = { 'Nhánh Git': { rich_text: [{ text: { content: BRANCH } }] } };
    if (status) properties['Trạng thái'] = { select: { name: status } };
    await call(`/pages/${page.id}`, 'PATCH', { properties });

    const notes = [`Kiểm tra tự động, nhánh ${BRANCH}, commit ${short}: ${ciOk ? 'đạt' : 'KHÔNG đạt'}.`];
    if (info.done && !ciOk) notes.push('Vai báo [xong] nhưng kiểm tra không đạt, giữ nguyên trạng thái.');
    if (info.done && ciOk && !hasResult) notes.push('Vai báo [xong] nhưng cột Kết quả còn trống, chưa chuyển sang Chờ tích hợp.');
    if (status) notes.push(`Trạng thái: ${current} thành ${status}.`);
    if (RUN_URL) notes.push(`Chi tiết: ${RUN_URL}`);
    await call(`/blocks/${page.id}/children`, 'PATCH', {
      children: [{ object: 'block', type: 'paragraph', paragraph: { rich_text: [{ text: { content: notes.join(' ') } }] } }],
    });
    updates.push({ code, from: current, to: status ?? current });
    log.log(`${code}: ${current} -> ${status ?? current}`);
  }
  return { skipped: false, updates };
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  // Tin nhắn commit đọc từ file (cách nhau bằng dòng chỉ có ký tự \x1e), không bao giờ ghép vào lệnh shell.
  const raw = readFileSync(process.argv[2], 'utf8');
  const messages = raw.split('\x1e').map((s) => s.trim()).filter(Boolean);
  run(process.env, messages).catch((err) => {
    console.error(err.message);
    process.exit(1);
  });
}
