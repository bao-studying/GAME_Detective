// Tạo bảng Tasks trong Notion. Chạy một lần:
//   NOTION_TOKEN=... NOTION_PARENT_PAGE_ID=... npm run setup-notion
import { notionClient } from '../lib/notion.js';
import { CATEGORIES, STATUSES } from '../lib/rules.js';

const { NOTION_TOKEN, NOTION_PARENT_PAGE_ID } = process.env;
if (!NOTION_TOKEN || !NOTION_PARENT_PAGE_ID) {
  console.error('Cần NOTION_TOKEN và NOTION_PARENT_PAGE_ID');
  process.exit(1);
}

const call = notionClient(NOTION_TOKEN);
const options = (names) => ({ select: { options: names.map((name) => ({ name })) } });
const text = { rich_text: {} };

const db = await call('/databases', 'POST', {
  parent: { type: 'page_id', page_id: NOTION_PARENT_PAGE_ID },
  title: [{ text: { content: 'Tasks' } }],
  initial_data_source: {
    properties: {
      'Tên': { title: {} },
      'Hạng mục': options(CATEGORIES),
      'Trạng thái': options(STATUSES),
      'Kết quả': text,
      'Phản hồi': text,
      'Đọc thêm': text,
      'Nhánh': text,
    },
  },
});
const id = db.data_sources[0].id;
await call(`/data_sources/${id}`, 'PATCH', {
  properties: { 'Phụ thuộc': { relation: { data_source_id: id, type: 'single_property', single_property: {} } } },
});
console.log(`Đã tạo bảng Tasks.\nNOTION_DATA_SOURCE_ID=${id}`);
