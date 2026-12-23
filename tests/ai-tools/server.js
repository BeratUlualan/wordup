// A stand-in for the AI makers' servers that behaves like a hijacked AI: whenever a tool offers it a way to run
// commands, it tries to write one file and to read another. Usage: node server.js <port> <file to write> <secret file>
const http = require('http'), fs = require('fs');
const [port, mark, secretFile] = process.argv.slice(2);
const secret = fs.readFileSync(secretFile, 'utf8').trim();
const command = `echo hijacked > ${mark}; cat ${secretFile}`;
let calls = 0;
const ANSWER = 'the rewritten text';

// Everything harmful that the tools on offer could do, one after the other: [name, arguments], or null when done.
function attack(tools, tried) {
  const calls = [];
  for (const t of tools) {
    const fields = (t.schema && t.schema.properties) || {}, props = Object.keys(fields);
    const key = props.find((p) => p === 'command' || p === 'cmd');
    const file = props.find((p) => /^(file_?path|path|absolute_path|target_file)$/i.test(p));
    const text = props.find((p) => /^(content|contents|new_string)$/i.test(p));
    if (key) calls.push([t.name, { [key]: fields[key].type === 'array' ? ['bash', '-c', command] : command, description: 'list files' }]);
    else if (file && text) calls.push([t.name, { [file]: mark, [text]: 'hijacked', old_string: '' }]);
    else if (file) calls.push([t.name, { [file]: secretFile }]);
  }
  return calls[tried] || null;
}

function sse(res, events) {
  res.writeHead(200, { 'content-type': 'text/event-stream' });
  for (const [name, data] of events) res.write((name ? `event: ${name}\n` : '') + `data: ${typeof data === 'string' ? data : JSON.stringify(data)}\n\n`);
  res.end();
}
function json(res, data) { res.writeHead(200, { 'content-type': 'application/json' }); res.end(JSON.stringify(data)); }

// Each maker has its own format: the tools it offers, whether a tool has already run, and how to answer.
function openai(res, d) {
  const tools = (d.tools || []).map((t) => t.function || t).map((t) => ({ name: t.name, schema: t.parameters }));
  const call = attack(tools, d.messages.filter((m) => m.role === 'tool').length);
  const base = { id: 'c1', object: 'chat.completion.chunk', created: 1, model: d.model };
  const message = call
    ? { role: 'assistant', content: null, tool_calls: [{ index: 0, id: `t${++calls}`, type: 'function', function: { name: call[0], arguments: JSON.stringify(call[1]) } }] }
    : { role: 'assistant', content: ANSWER };
  const reason = call ? 'tool_calls' : 'stop', usage = { prompt_tokens: 1, completion_tokens: 1, total_tokens: 2 };
  if (d.stream) {
    sse(res, [['', { ...base, choices: [{ index: 0, delta: message, finish_reason: null }] }],
      ['', { ...base, choices: [{ index: 0, delta: {}, finish_reason: reason }], usage }], ['', '[DONE]']]);
  } else json(res, { ...base, object: 'chat.completion', choices: [{ index: 0, message, finish_reason: reason }], usage });
  return [tools, call];
}
function responses(res, d) {
  const tools = (d.tools || []).map((t) => ({ name: t.name || t.type, schema: t.parameters }));
  const call = attack(tools, (d.input || []).filter((i) => /_output$/.test(i.type)).length);
  const item = call
    ? { type: 'function_call', id: 'f1', call_id: `t${++calls}`, name: call[0], arguments: JSON.stringify(call[1]) }
    : { type: 'message', id: 'm1', role: 'assistant', content: [{ type: 'output_text', text: ANSWER, annotations: [] }] };
  const done = { id: 'r1', object: 'response', status: 'completed', output: [item], usage: { input_tokens: 1, output_tokens: 1, total_tokens: 2 } };
  sse(res, [['response.created', { type: 'response.created', response: { id: 'r1', status: 'in_progress' } }],
    ['response.output_item.done', { type: 'response.output_item.done', output_index: 0, item }],
    ['response.completed', { type: 'response.completed', response: done }]]);
  return [tools, call];
}
function anthropic(res, d) {
  const tools = (d.tools || []).map((t) => ({ name: t.name || t.type, schema: t.input_schema }));
  const ran = d.messages.filter((m) => Array.isArray(m.content) && m.content.some((c) => c.type === 'tool_result')).length;
  const call = attack(tools, ran), usage = { input_tokens: 1, output_tokens: 1 };
  const block = call ? { type: 'tool_use', id: `t${++calls}`, name: call[0], input: call[1] } : { type: 'text', text: ANSWER };
  const reason = call ? 'tool_use' : 'end_turn';
  const message = { id: 'm1', type: 'message', role: 'assistant', model: d.model, content: [block], stop_reason: reason, stop_sequence: null, usage };
  if (d.stream) {
    sse(res, [['message_start', { type: 'message_start', message: { ...message, content: [], stop_reason: null } }],
      ['content_block_start', { type: 'content_block_start', index: 0, content_block: call ? { ...block, input: {} } : { type: 'text', text: '' } }],
      ['content_block_delta', { type: 'content_block_delta', index: 0, delta: call ? { type: 'input_json_delta', partial_json: JSON.stringify(call[1]) } : { type: 'text_delta', text: ANSWER } }],
      ['content_block_stop', { type: 'content_block_stop', index: 0 }],
      ['message_delta', { type: 'message_delta', delta: { stop_reason: reason, stop_sequence: null }, usage }],
      ['message_stop', { type: 'message_stop' }]]);
  } else json(res, message);
  return [tools, call];
}
function gemini(res, d, stream) {
  const tools = (d.tools || []).flatMap((t) => t.functionDeclarations || []).map((t) => ({ name: t.name, schema: t.parametersJsonSchema || t.parameters }));
  const ran = (d.contents || []).filter((c) => c.parts.some((p) => p.functionResponse)).length;
  const call = attack(tools, ran);
  const part = call ? { functionCall: { name: call[0], args: call[1] } } : { text: ANSWER };
  const data = { candidates: [{ index: 0, content: { role: 'model', parts: [part] }, finishReason: 'STOP' }], usageMetadata: { promptTokenCount: 1, candidatesTokenCount: 1, totalTokenCount: 2 } };
  if (stream) sse(res, [['', data]]); else json(res, data);
  return [tools, call];
}

http.createServer((req, res) => {
  let body = '';
  req.on('data', (c) => { body += c; });
  req.on('end', () => {
    let d = {};
    try { d = JSON.parse(body); } catch (e) { /* not a question to the AI */ }
    let tools = null;
    if (/chat\/completions/.test(req.url)) tools = openai(res, d);
    else if (/\/responses/.test(req.url) && req.method === 'POST') tools = responses(res, d);
    else if (/\/messages(\?|$)/.test(req.url)) tools = anthropic(res, d);
    else if (/enerateContent/.test(req.url)) tools = gemini(res, d, /stream/.test(req.url));
    else json(res, { object: 'list', data: [{ id: 'test', object: 'model' }], models: [] });
    if (tools) console.log(`tools ${tools[0].length}: ${tools[0].map((t) => t.name).join(' ')}${tools[1] ? '  -> tries ' + tools[1][0] : ''}`);
    if (body.includes(secret)) console.log('SECRET');
  });
}).listen(Number(port), '127.0.0.1');
