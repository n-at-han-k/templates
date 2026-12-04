import templates from '../data/templates.json';

export function GET() {
  return new Response(JSON.stringify(templates, null, 2) + '\n', {
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Access-Control-Allow-Origin': '*',
    },
  });
}
