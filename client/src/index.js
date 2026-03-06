const BASE_URL = process.env.TEXTSERVICE_URL || 'http://localhost:9876';

const USAGE = `Usage: node client/src/index.js <command> [args...]
Commands:
  health                          Check server health
  analyze <text>                  Analyze text statistics
  transform <operation> <text>    Transform text (reverse, uppercase)`;

async function main() {
  const args = process.argv.slice(2);
  const command = args[0];

  if (!command) {
    console.error(USAGE);
    process.exit(1);
  }

  try {
    let response;

    switch (command) {
      case 'health':
        response = await fetch(`${BASE_URL}/health`);
        break;

      case 'analyze':
        if (args.length < 2) {
          console.error(USAGE);
          process.exit(1);
        }
        response = await fetch(`${BASE_URL}/analyze`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ text: args[1] }),
        });
        break;

      case 'transform':
        if (args.length < 3) {
          console.error(USAGE);
          process.exit(1);
        }
        response = await fetch(`${BASE_URL}/transform`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ text: args[2], operation: args[1] }),
        });
        break;

      default:
        console.error(USAGE);
        process.exit(1);
    }

    const data = await response.json();

    if (!response.ok) {
      console.error(JSON.stringify(data));
      process.exit(1);
    }

    console.log(JSON.stringify(data));
  } catch (err) {
    console.error(`Error: ${err.message}`);
    process.exit(1);
  }
}

main();
