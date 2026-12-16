// Một mật khẩu chung, phiên lưu trong cookie có chữ ký.
import { createHmac, createHash, timingSafeEqual, randomBytes } from 'node:crypto';

const WEEK = 7 * 24 * 3600 * 1000;
const same = (a, b) => timingSafeEqual(createHash('sha256').update(a).digest(), createHash('sha256').update(b).digest());

export function auth(password, { now = Date.now } = {}) {
  const secret = randomBytes(32);
  const sign = (exp) => createHmac('sha256', secret).update(String(exp)).digest('base64url');
  const fails = new Map();

  return {
    enabled: Boolean(password),
    check(cookieHeader = '') {
      if (!password) return true;
      const value = /(?:^|;\s*)vp=([^;]+)/.exec(cookieHeader)?.[1];
      const [exp, mac] = value?.split('.') ?? [];
      return Boolean(mac) && Number(exp) > now() && same(mac, sign(exp));
    },
    /** Trả về cookie, hoặc null nếu sai; ném lỗi 429 khi thử quá nhiều. */
    login(attempt, ip, secure) {
      const f = fails.get(ip);
      if (f && f.count >= 5 && now() - f.at < 15 * 60000) {
        throw Object.assign(new Error('Sai quá nhiều lần, thử lại sau 15 phút.'), { status: 429 });
      }
      if (!same(String(attempt ?? ''), password)) {
        fails.set(ip, { count: f && now() - f.at < 15 * 60000 ? f.count + 1 : 1, at: now() });
        return null;
      }
      fails.delete(ip);
      const exp = now() + WEEK;
      return `vp=${exp}.${sign(exp)}; HttpOnly; SameSite=Strict; Path=/; Max-Age=${WEEK / 1000}${secure ? '; Secure' : ''}`;
    },
  };
}
