// Luật của dự án, theo trang Notion "Hướng dẫn cho Claude".
export const STATUSES = ['To do', 'Doing', 'Chờ tích hợp', 'Done', 'Blocked', 'Cần sửa'];
export const CATEGORIES = ['Dữ liệu', 'Logic', 'Giao diện'];

export const ROLES = [
  { id: 'db', name: 'DỮ LIỆU (Db)', category: 'Dữ liệu', dirs: 'data/, dialogue/', branch: 'hm/du-lieu' },
  { id: 'be', name: 'LOGIC (Be)', category: 'Logic', dirs: 'scripts/, scenes/ (trừ scenes/ui/), addons/', branch: 'hm/logic' },
  { id: 'fe', name: 'GIAO DIỆN (Fe)', category: 'Giao diện', dirs: 'scenes/ui/, art/, audio/', branch: 'hm/giao-dien' },
  { id: 'dp', name: 'ĐIỀU PHỐI', category: null, dirs: 'không viết tính năng', branch: 'main' },
];

/** Phụ thuộc chưa Done (khớp theo id hoặc tên task). */
export function unmetDeps(task, tasks) {
  return task.deps
    .map((ref) => tasks.find((t) => t.id === ref || t.title === ref) ?? { title: ref, status: 'không tìm thấy' })
    .filter((t) => t.status !== 'Done');
}

/** Task một vai nên làm: đang Doing trước, rồi Cần sửa, rồi To do đã đủ phụ thuộc. */
export function nextTask(roleId, tasks) {
  const role = ROLES.find((r) => r.id === roleId);
  if (!role?.category) return null;
  const mine = tasks.filter((t) => t.category === role.category);
  return (
    mine.find((t) => t.status === 'Doing') ??
    mine.find((t) => t.status === 'Cần sửa') ??
    mine.find((t) => t.status === 'To do' && unmetDeps(t, tasks).length === 0) ??
    null
  );
}

export function progress(tasks) {
  return CATEGORIES.map((category) => {
    const all = tasks.filter((t) => t.category === category);
    const done = all.filter((t) => t.status === 'Done').length;
    return { category, done, total: all.length, percent: all.length ? Math.round((done * 100) / all.length) : 0 };
  });
}
