import { jest, describe, test, expect, beforeEach } from '@jest/globals';
import { execFile } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const __dirname = dirname(fileURLToPath(import.meta.url));
const CLI = join(__dirname, '..', 'src', 'index.js');

function run(args, env = {}) {
  return new Promise((resolve) => {
    execFile('node', [CLI, ...args], {
      env: { ...process.env, ...env },
      timeout: 5000,
    }, (error, stdout, stderr) => {
      resolve({
        exitCode: error ? error.code ?? 1 : 0,
        stdout: stdout.trim(),
        stderr: stderr.trim(),
      });
    });
  });
}

// Use a port that nothing is listening on for error tests
const DEAD_URL = 'http://127.0.0.1:19999';

describe('CLI client', () => {
  describe('health command', () => {
    test('prints health JSON on success', async () => {
      // We need a mock server; use a simple inline HTTP server
      const { createServer } = await import('node:http');
      const server = createServer((req, res) => {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ status: 'ok' }));
      });
      await new Promise(r => server.listen(0, '127.0.0.1', r));
      const port = server.address().port;
      try {
        const result = await run(['health'], { TEXTSERVICE_URL: `http://127.0.0.1:${port}` });
        expect(result.exitCode).toBe(0);
        expect(result.stdout).toBe('{"status":"ok"}');
      } finally {
        server.close();
      }
    });
  });

  describe('analyze command', () => {
    test('sends text and prints analysis result', async () => {
      const { createServer } = await import('node:http');
      const server = createServer((req, res) => {
        let body = '';
        req.on('data', chunk => { body += chunk; });
        req.on('end', () => {
          const parsed = JSON.parse(body);
          expect(parsed.text).toBe('The quick brown fox. Jumped.');
          res.writeHead(200, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ word_count: 5, char_count: 28, sentence_count: 2 }));
        });
      });
      await new Promise(r => server.listen(0, '127.0.0.1', r));
      const port = server.address().port;
      try {
        const result = await run(['analyze', 'The quick brown fox. Jumped.'], { TEXTSERVICE_URL: `http://127.0.0.1:${port}` });
        expect(result.exitCode).toBe(0);
        expect(result.stdout).toBe('{"word_count":5,"char_count":28,"sentence_count":2}');
      } finally {
        server.close();
      }
    });

    test('exits 1 when text argument is missing', async () => {
      const result = await run(['analyze'], { TEXTSERVICE_URL: DEAD_URL });
      expect(result.exitCode).toBe(1);
    });
  });

  describe('transform command', () => {
    test('sends operation and text, prints result', async () => {
      const { createServer } = await import('node:http');
      const server = createServer((req, res) => {
        let body = '';
        req.on('data', chunk => { body += chunk; });
        req.on('end', () => {
          const parsed = JSON.parse(body);
          expect(parsed.operation).toBe('reverse');
          expect(parsed.text).toBe('hello world');
          res.writeHead(200, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ result: 'dlrow olleh' }));
        });
      });
      await new Promise(r => server.listen(0, '127.0.0.1', r));
      const port = server.address().port;
      try {
        const result = await run(['transform', 'reverse', 'hello world'], { TEXTSERVICE_URL: `http://127.0.0.1:${port}` });
        expect(result.exitCode).toBe(0);
        expect(result.stdout).toBe('{"result":"dlrow olleh"}');
      } finally {
        server.close();
      }
    });

    test('uppercase transform works', async () => {
      const { createServer } = await import('node:http');
      const server = createServer((req, res) => {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ result: 'HELLO WORLD' }));
      });
      await new Promise(r => server.listen(0, '127.0.0.1', r));
      const port = server.address().port;
      try {
        const result = await run(['transform', 'uppercase', 'hello world'], { TEXTSERVICE_URL: `http://127.0.0.1:${port}` });
        expect(result.exitCode).toBe(0);
        expect(result.stdout).toBe('{"result":"HELLO WORLD"}');
      } finally {
        server.close();
      }
    });

    test('exits 1 when arguments are missing', async () => {
      const result = await run(['transform', 'reverse'], { TEXTSERVICE_URL: DEAD_URL });
      expect(result.exitCode).toBe(1);
    });
  });

  describe('error handling', () => {
    test('exits 1 on HTTP error response', async () => {
      const { createServer } = await import('node:http');
      const server = createServer((req, res) => {
        res.writeHead(400, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ detail: 'Unsupported operation: rot13. Supported: reverse, uppercase' }));
      });
      await new Promise(r => server.listen(0, '127.0.0.1', r));
      const port = server.address().port;
      try {
        const result = await run(['transform', 'rot13', 'hello'], { TEXTSERVICE_URL: `http://127.0.0.1:${port}` });
        expect(result.exitCode).toBe(1);
      } finally {
        server.close();
      }
    });

    test('exits 1 when server is unreachable', async () => {
      const result = await run(['health'], { TEXTSERVICE_URL: DEAD_URL });
      expect(result.exitCode).toBe(1);
    });

    test('exits 1 with no arguments', async () => {
      const result = await run([], { TEXTSERVICE_URL: DEAD_URL });
      expect(result.exitCode).toBe(1);
      expect(result.stderr).toContain('Usage:');
    });

    test('exits 1 with unknown command', async () => {
      const result = await run(['unknown'], { TEXTSERVICE_URL: DEAD_URL });
      expect(result.exitCode).toBe(1);
    });
  });
});
