import { execFile } from 'node:child_process';
import { createServer } from 'node:http';
import { describe, test, expect, beforeAll, afterAll } from '@jest/globals';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const __dirname = dirname(fileURLToPath(import.meta.url));
const CLI = join(__dirname, '..', 'src', 'index.js');

let server;
let baseUrl;

function run(...args) {
  return new Promise((resolve) => {
    execFile('node', [CLI, ...args], {
      env: { ...process.env, TEXTSERVICE_URL: baseUrl },
    }, (error, stdout, stderr) => {
      resolve({
        exitCode: error ? error.code : 0,
        stdout: stdout.trim(),
        stderr: stderr.trim(),
      });
    });
  });
}

beforeAll((done) => {
  server = createServer((req, res) => {
    if (req.method === 'GET' && req.url === '/health') {
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ status: 'ok' }));
      return;
    }

    let body = '';
    req.on('data', (chunk) => { body += chunk; });
    req.on('end', () => {
      const data = JSON.parse(body);

      if (req.url === '/analyze') {
        const text = data.text;
        const word_count = text.split(/\s+/).filter(Boolean).length;
        const char_count = text.length;
        const sentence_count = (text.match(/[.!?]/g) || []).length;
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ word_count, char_count, sentence_count }));
        return;
      }

      if (req.url === '/transform') {
        if (data.operation === 'reverse') {
          res.writeHead(200, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ result: [...data.text].reverse().join('') }));
        } else if (data.operation === 'uppercase') {
          res.writeHead(200, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ result: data.text.toUpperCase() }));
        } else {
          res.writeHead(400, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({
            detail: `Unsupported operation: ${data.operation}. Supported: reverse, uppercase`,
          }));
        }
        return;
      }

      res.writeHead(404);
      res.end();
    });
  });

  server.listen(0, () => {
    baseUrl = `http://localhost:${server.address().port}`;
    done();
  });
});

afterAll((done) => {
  server.close(done);
});

describe('TextService CLI', () => {
  test('health command', async () => {
    const result = await run('health');
    expect(result.exitCode).toBe(0);
    expect(result.stdout).toBe('{"status":"ok"}');
  });

  test('analyze command', async () => {
    const result = await run('analyze', 'The quick brown fox. Jumped.');
    expect(result.exitCode).toBe(0);
    expect(result.stdout).toBe('{"word_count":5,"char_count":28,"sentence_count":2}');
  });

  test('transform reverse command', async () => {
    const result = await run('transform', 'reverse', 'hello world');
    expect(result.exitCode).toBe(0);
    expect(result.stdout).toBe('{"result":"dlrow olleh"}');
  });

  test('transform uppercase command', async () => {
    const result = await run('transform', 'uppercase', 'hello world');
    expect(result.exitCode).toBe(0);
    expect(result.stdout).toBe('{"result":"HELLO WORLD"}');
  });

  test('non-200 response exits with code 1', async () => {
    const result = await run('transform', 'rot13', 'hello');
    expect(result.exitCode).toBe(1);
  });

  test('no arguments exits with code 1', async () => {
    const result = await run();
    expect(result.exitCode).toBe(1);
  });

  test('unknown command exits with code 1', async () => {
    const result = await run('unknown');
    expect(result.exitCode).toBe(1);
  });

  test('analyze without text exits with code 1', async () => {
    const result = await run('analyze');
    expect(result.exitCode).toBe(1);
  });

  test('transform without enough args exits with code 1', async () => {
    const result = await run('transform', 'reverse');
    expect(result.exitCode).toBe(1);
  });
});
