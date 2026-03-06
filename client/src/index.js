const BASE_URL = process.env.TEXTSERVICE_URL || 'http://localhost:9876';

const USAGE = `Usage: node client/src/index.js <command> [args...]
Commands:
  health                          Check server health
  analyze <text>                  Analyze text statistics
  transform <operation> <text>    Transform text (reverse, uppercase)`;

async function main(args) {
  const command = args[0];

  if (!command) {
    process.stderr.write(USAGE + '\n');
    process.exit(1);
  }

  try {
    let response;

    if (command === 'health') {
      response = await fetch(`${BASE_URL}/health`);
    } else if (command === 'analyze') {
      const text = args[1];
      if (text === undefined) {
        process.stderr.write(USAGE + '\n');
        process.exit(1);
      }
      response = await fetch(`${BASE_URL}/analyze`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ text }),
      });
    } else if (command === 'transform') {
      const operation = args[1];
      const text = args[2];
      if (operation === undefined || text === undefined) {
        process.stderr.write(USAGE + '\n');
        process.exit(1);
      }
      response = await fetch(`${BASE_URL}/transform`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ text, operation }),
      });
    } else {
      process.stderr.write(`Unknown command: ${command}\n`);
      process.exit(1);
    }

    if (!response.ok) {
      const body = await response.text();
      process.stderr.write(body + '\n');
      process.exit(1);
    }

    const data = await response.json();
    process.stdout.write(JSON.stringify(data) + '\n');
  } catch (err) {
    process.stderr.write(`Error: ${err.message}\n`);
    process.exit(1);
  }
}

main(process.argv.slice(2));
