import http from 'k6/http';
import { check } from 'k6';

export const options = {
  stages: [{ duration: '30s', target: 50 }, { duration: '3m', target: 50 }, { duration: '15s', target: 0 }],
  thresholds: { http_req_failed: ['rate<0.01'] },
};
export default function () {
  check(http.get(`${__ENV.BASE_URL}/api/reservas`), { 'status 200': (r) => r.status === 200 });
}
