import { officeScene } from './office.js';

const $ = (selector) => document.querySelector(selector);
let board;

// Mọi nội dung từ Notion và AI đều đưa vào bằng textContent, không dùng innerHTML.
function el(tag, props = {}, ...children) {
  const node = Object.assign(document.createElement(tag), props);
  node.append(...children.filter(Boolean));
  return node;
}

async function api(path, body) {
  const res = await fetch(path, body && {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  const data = await res.json().catch(() => ({ error: `Lỗi ${res.status}` }));
  if (res.status === 401 && path !== '/api/login') showLogin();
  if (!res.ok) throw new Error(data.error);
  return data;
}

function showLogin() {
  $('#app').hidden = true;
  $('#login').hidden = false;
}

const report = (err) => { $('#error').textContent = err.message; };
const button = (label, onclick, props = {}) =>
  el('button', { type: 'button', textContent: label, onclick: () => Promise.resolve(onclick()).catch((e) => openDialog('Lỗi', el('p', { textContent: e.message }))), ...props });

function openDialog(title, ...content) {
  $('#dialog-title').textContent = title;
  $('#dialog-body').replaceChildren(...content);
  if (!$('#dialog').open) $('#dialog').showModal();
}

function copyable(text) {
  const area = el('textarea', { value: text, rows: 14 });
  const copy = button('Copy', async () => {
    try {
      await navigator.clipboard.writeText(area.value);
      copy.textContent = 'Đã copy';
    } catch {
      area.select();
      copy.textContent = 'Nhấn Ctrl+C để copy';
    }
  });
  return el('div', {}, area, el('div', { className: 'row' }, copy,
    el('a', { href: 'https://claude.ai/new', target: '_blank', rel: 'noopener', textContent: 'Mở Claude' })));
}

async function showPacket(body) {
  const { text } = await api('/api/packet', body);
  openDialog('Phiếu giao việc', el('p', { textContent: 'Copy rồi dán vào chat Claude của vai này.' }), copyable(text));
}

async function intern(job, extra = {}) {
  scene.busy(true);
  openDialog('Thực tập sinh', el('p', { textContent: 'Đang làm...' }));
  try {
    return await api('/api/intern', { job, ...extra });
  } finally {
    scene.busy(false);
  }
}

function showDrafts(drafts, model) {
  const cards = drafts.map((draft) => {
    const title = el('input', { value: draft.title });
    const category = el('select', {}, ...board.categories.map((c) => el('option', { value: c, textContent: c })));
    category.value = draft.category;
    const content = el('textarea', { value: draft.content, rows: 4 });
    const create = button('Duyệt và tạo task', async () => {
      create.disabled = true;
      try {
        await api('/api/task/create', { title: title.value, category: category.value, content: content.value });
        create.textContent = 'Đã tạo';
        await refresh();
      } catch (err) {
        create.disabled = false;
        throw err;
      }
    });
    return el('fieldset', {}, title, category, content, create);
  });
  openDialog(`Task nháp (${model})`, ...(cards.length ? cards : [el('p', { textContent: 'Không soạn được task nào, hãy mô tả rõ hơn.' })]));
}

async function openTask(id) {
  const task = await api(`/api/task?id=${encodeURIComponent(id)}`);
  const role = board.roles.find((r) => r.category === task.category);
  const status = el('select', {}, ...board.statuses.map((s) => el('option', { value: s, textContent: s })));
  status.value = task.status;
  const feedback = el('textarea', { value: task.feedback, rows: 3, placeholder: 'Phản hồi (bắt buộc khi Cần sửa)' });
  const note = el('textarea', { rows: 5, hidden: true });
  const ask = async (job) => {
    const out = await intern(job, { taskId: id });
    await openTask(id);
    const box = $('#dialog-body textarea[data-note]');
    box.hidden = false;
    box.value = out.text;
  };
  note.dataset.note = '1';

  openDialog(task.title,
    el('p', { textContent: `${task.category} · ${task.status}${task.branch ? ` · ${task.branch}` : ''}` }),
    task.url && el('a', { href: task.url, target: '_blank', rel: 'noopener', textContent: 'Mở trong Notion' }),
    el('pre', { textContent: task.content || '(chưa có mô tả)' }),
    task.result && el('p', { textContent: `Kết quả: ${task.result}` }),
    el('div', { className: 'row' },
      role && button('Tạo phiếu giao việc', () => showPacket({ roleId: role.id, taskId: id, note: note.value })),
      board.interns && button('Thực tập sinh ghi chú', () => ask('ghi-chu')),
      board.interns && button('Thực tập sinh kiểm tra', () => ask('kiem-tra'))),
    note,
    el('h3', { textContent: 'Cập nhật (ghi vào Notion)' }),
    status, feedback,
    button('Lưu', async () => {
      if (!confirm(`Ghi trạng thái "${status.value}" vào task này?`)) return;
      await api('/api/task/update', { id, status: status.value, feedback: feedback.value });
      $('#dialog').close();
      await refresh();
    }));
}

function roleCard(role) {
  const task = board.tasks.find((t) => t.id === role.taskId);
  const card = el('article', { id: `role-${role.id}`, tabIndex: -1 }, el('h3', { textContent: role.name }));
  if (role.id === 'dp') {
    card.append(el('div', { className: 'row' },
      button('Chia task', () => showPacket({ roleId: 'dp', mode: 'chia' })),
      button('Tích hợp', () => showPacket({ roleId: 'dp', mode: 'tich-hop' })),
      button('Báo cáo', () => showPacket({ roleId: 'dp', mode: 'bao-cao' }))));
  } else if (task) {
    card.append(
      el('p', { textContent: `${task.title} (${task.status})` }),
      el('div', { className: 'row' },
        button('Giao cho Claude', () => showPacket({ roleId: role.id, taskId: task.id })),
        button('Xem', () => openTask(task.id))));
  } else {
    card.append(el('p', { textContent: 'Chưa có việc sẵn sàng.' }));
  }
  return card;
}

function actorFor(role) {
  if (role.id === 'dp') {
    const waiting = board.tasks.filter((t) => t.status === 'Chờ tích hợp').length;
    return { state: waiting ? 'work' : 'idle', label: waiting ? `${waiting} chờ gộp` : '' };
  }
  const mine = board.tasks.filter((t) => t.category === role.category);
  const doing = mine.find((t) => t.status === 'Doing');
  if (doing) return { state: 'work', label: doing.title };
  const stuck = mine.find((t) => t.status === 'Blocked' || t.status === 'Cần sửa');
  return stuck ? { state: 'help', label: stuck.title } : { state: 'idle', label: '' };
}

function render() {
  $('#banner').textContent = [board.demo && 'DỮ LIỆU MẪU (chưa nối Notion)', !board.interns && 'Chưa có thực tập sinh (thiếu GEMINI_API_KEY)']
    .filter(Boolean).join(' · ');
  scene.update(Object.fromEntries(board.roles.map((r) => [r.id, actorFor(r)])));
  $('#roles').replaceChildren(...board.roles.map(roleCard));
  $('#progress').replaceChildren(...board.progress.map((p) =>
    el('label', { className: 'progress' }, el('span', { textContent: `${p.category}: ${p.done}/${p.total} (${p.percent}%)` }),
      el('progress', { max: 100, value: p.percent }))));
  $('#board').replaceChildren(...board.statuses.map((status) => {
    const items = board.tasks.filter((t) => t.status === status);
    return el('div', { className: 'column' }, el('h3', { textContent: `${status} (${items.length})` }),
      ...items.map((t) => button(t.title, () => openTask(t.id), {
        className: 'task',
        title: t.waiting.length ? `Chờ: ${t.waiting.join(', ')}` : t.category,
      })));
  }));
  for (const b of document.querySelectorAll('[data-job]')) b.disabled = !board.interns;
}

async function refreshGithub() {
  const data = await api('/api/github');
  $('#github').textContent = !data ? '' : data.error ? `GitHub: ${data.error}` : [
    ...data.branches.map((b) => `${b.branch}: ${b.ahead === null ? 'chưa có' : `${b.ahead} commit chờ gộp`}`),
    data.build && `Build main: ${data.build.state}`,
  ].filter(Boolean).join(' · ');
}

async function refresh() {
  board = await api('/api/board');
  $('#login').hidden = true;
  $('#app').hidden = false;
  $('#error').textContent = '';
  render();
}

const scene = officeScene($('#office'), (id) => $(`#role-${id}`)?.focus());

for (const node of document.querySelectorAll('[data-job]')) {
  node.onclick = async () => {
    try {
      const out = await intern(node.dataset.job, { input: $('#intern-input').value });
      if (out.drafts) showDrafts(out.drafts, out.model);
      else openDialog(`Thực tập sinh (${out.model})`, el('pre', { textContent: out.text }));
    } catch (err) {
      openDialog('Lỗi', el('p', { textContent: err.message }));
    }
  };
}

$('#login').onsubmit = async (event) => {
  event.preventDefault();
  try {
    await api('/api/login', { password: $('#password').value });
    $('#password').value = '';
    $('#login-error').textContent = '';
    await refresh();
    await refreshGithub();
  } catch (err) {
    $('#login-error').textContent = err.message;
  }
};

refresh().then(refreshGithub).catch(report);
// Chỉ hỏi Notion khi đang có người xem.
setInterval(() => {
  if (!document.hidden && !$('#app').hidden) refresh().then(refreshGithub).catch(report);
}, 30000);
