import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = __ENV.BASE_URL ||
  'http://bazarbd-alb-260187552.ap-south-1.elb.amazonaws.com';

export const options = {
  vus: 1,
  duration: '30s',
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<2000'],
  },
};

export default function () {
  const response = http.get(`${BASE_URL}/api/health`);

  check(response, {
    'HTTP status is 200': (r) => r.status === 200,
    'Database is connected': (r) =>
      r.json('database') === 'connected',
  });

  sleep(1);
}