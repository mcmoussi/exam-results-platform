import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = __ENV.BASE_URL;

if (!BASE_URL) {
    throw new Error('BASE_URL environment variable is required');
}

const candidates = [
    '100001',
    '100002',
    '100003',
    '100004',
    '100005',
];

export const options = {
    stages: [
        { duration: '30s', target: 10 },
        { duration: '1m', target: 30 },
        { duration: '1m', target: 60 },
        { duration: '1m', target: 100 },
        { duration: '1m30s', target: 100 },
        { duration: '30s', target: 0 },
    ],

    thresholds: {
        http_req_failed: [
            {
                threshold: 'rate<0.01',
                abortOnFail: true,
                delayAbortEval: '30s',
            },
        ],
        http_req_duration: [
            'p(95)<500',
            'p(99)<1000',
        ],
        checks: ['rate>0.99'],
    },

    summaryTrendStats: [
        'avg',
        'min',
        'med',
        'max',
        'p(90)',
        'p(95)',
        'p(99)',
    ],
};

export default function () {
    const candidateId =
        candidates[Math.floor(Math.random() * candidates.length)];

    const response = http.get(
        `${BASE_URL}/api/results/${candidateId}`,
        {
            timeout: '10s',
            tags: {
                name: 'GET /api/results/{candidate_id}',
            },
        }
    );

    let result = null;

    try {
        result = response.json();
    } catch {
        result = null;
    }

    check(response, {
        'HTTP status is 200': (r) => r.status === 200,
        'Correct candidate returned': () =>
            result !== null && result.candidate_id === candidateId,
        'Score is valid': () =>
            result !== null &&
            typeof result.score === 'number' &&
            result.score >= 0 &&
            result.score <= 20,
        'Exam status is valid': () =>
            result !== null &&
            ['Passed', 'Failed'].includes(result.status),
    });

    sleep(1);
}
