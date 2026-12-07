/**
 * Multi-provider chat adapter for the GraphRAG agent (agent.js): chat(messages, config) ->
 * assistant text, listModels(config) -> selectable models, testConnection(config) -> a check
 * of key, endpoint and model in one go. Three wire formats:
 *
 *   - "openai" kind: POST {endpoint}/chat/completions - OpenAI itself and every
 *     OpenAI-compatible endpoint (OpenRouter, Mistral, Groq, DeepSeek, Ollama, LM Studio,
 *     vLLM, a university gateway, ...) via the "custom" provider
 *   - "anthropic" kind: POST {endpoint}/v1/messages with the CORS opt-in header
 *     anthropic-dangerous-direct-browser-access
 *   - "google" kind: POST {endpoint}/v1beta/models/{model}:generateContent, key in the
 *     x-goog-api-key header (not in the URL, so it never lands in logs or history)
 *
 * Browser-CORS status (preflights checked 2026-12-07): Anthropic, OpenAI, Google Gemini,
 * OpenRouter, Mistral, Groq, DeepSeek and the Uni Bern GPUStack (gpustack.unibe.ch, GPUStack
 * v2.2.3, API under /v1) accept direct browser requests. A local Ollama only
 * accepts pages served from localhost unless OLLAMA_ORIGINS names the site's origin.
 *
 * Keys are user-supplied and stored in localStorage only. Messages: [{role, content}] with
 * roles "system" | "user" | "assistant" (translated per provider). config:
 * {provider, endpoint, key, model, signal?} - signal is an AbortSignal for the Stop button.
 */

export const PROVIDERS = {
  anthropic: {
    label: "Anthropic (Claude)",
    kind: "anthropic",
    endpoint: "https://api.anthropic.com",
    defaultModel: "",
    keyHint: "sk-ant-…",
    keyUrl: "https://platform.claude.com/settings/keys",
  },
  openai: {
    label: "OpenAI",
    kind: "openai",
    endpoint: "https://api.openai.com/v1",
    defaultModel: "",
    keyHint: "sk-…",
    keyUrl: "https://platform.openai.com/api-keys",
  },
  google: {
    label: "Google Gemini",
    kind: "google",
    endpoint: "https://generativelanguage.googleapis.com",
    defaultModel: "",
    keyHint: "AIza…",
    keyUrl: "https://aistudio.google.com/apikey",
  },
  ollama: {
    label: "Ollama (local)",
    kind: "openai",
    endpoint: "http://localhost:11434/v1",
    defaultModel: "",
    keyHint: "no key needed",
    keyOptional: true,
    editableEndpoint: true,
    note: "Uses the Ollama running on this computer, nothing leaves your machine. Ollama " +
      "answers pages served from localhost out of the box. For the public website, start it " +
      "with OLLAMA_ORIGINS set to the site's origin (e.g. https://michaelscho.github.io). " +
      "Pick a model with a large context window, the agent's prompt alone has several thousand tokens.",
  },
  custom: {
    label: "OpenAI-compatible endpoint (other models)",
    kind: "openai",
    endpoint: "",
    defaultModel: "",
    keyHint: "API key (leave empty for a local server)",
    keyOptional: true,
    editableEndpoint: true,
    note: "Any server that speaks the OpenAI chat-completions format. Enter its base URL " +
      "(the part before /chat/completions). A local Ollama only answers pages served from " +
      "localhost unless OLLAMA_ORIGINS allows this site.",
  },
};

/** Base URLs offered as suggestions for the custom provider (all accept browser requests). */
export const ENDPOINT_PRESETS = [
  { label: "OpenRouter", url: "https://openrouter.ai/api/v1" },
  { label: "Mistral", url: "https://api.mistral.ai/v1" },
  { label: "Groq", url: "https://api.groq.com/openai/v1" },
  { label: "DeepSeek", url: "https://api.deepseek.com/v1" },
  { label: "Uni Bern GPUStack", url: "https://gpustack.unibe.ch/v1" },
  { label: "SAIA / AcademicCloud", url: "https://chat-ai.academiccloud.de/v1" },
  { label: "LM Studio (local)", url: "http://localhost:1234/v1" },
];

// --- errors ------------------------------------------------------------------------------------

export class LlmError extends Error {
  /** kind: "network" | "auth" | "not_found" | "rate_limit" | "bad_request" | "server" |
   *  "refusal" | "empty" | "aborted" | "config" */
  constructor(kind, message, status = null) {
    super(message);
    this.kind = kind;
    this.status = status;
  }
}

function kindForStatus(status) {
  if (status === 401 || status === 403) return "auth";
  if (status === 404) return "not_found";
  if (status === 429) return "rate_limit";
  if (status >= 500) return "server";
  return "bad_request";
}

/** Pulls the human-readable message out of the three providers' error bodies. */
async function errorFromResponse(resp) {
  const raw = await resp.text().catch(() => "");
  let detail = raw.slice(0, 300);
  try {
    const body = JSON.parse(raw);
    const e = Array.isArray(body) ? body[0]?.error : body.error;
    detail = (typeof e === "string" ? e : e?.message) || body.message || detail;
  } catch { /* not JSON - keep the raw text */ }
  // Google answers an invalid key with 400, not 401
  const kind = resp.status === 400 && /api[ _-]?key/i.test(detail) ? "auth" : kindForStatus(resp.status);
  return new LlmError(kind, `${resp.status}: ${detail || resp.statusText}`, resp.status);
}

async function request(url, init, signal) {
  let resp;
  try {
    resp = await fetch(url, { ...init, signal });
  } catch (err) {
    if (err.name === "AbortError") throw new LlmError("aborted", "Stopped.");
    throw new LlmError("network", err.message || "Failed to fetch");
  }
  if (!resp.ok) throw await errorFromResponse(resp);
  return resp.json();
}

/** A sentence a user can act on, for the settings panel and the chat log. */
export function explainError(err, config = {}) {
  const host = (() => { try { return new URL(config.endpoint).host; } catch { return "the endpoint"; } })();
  const local = /^(localhost|127\.0\.0\.1)/.test(host);
  switch (err?.kind) {
    case "aborted":
      return "Stopped.";
    case "config":
      return err.message;
    case "network":
      return `The browser could not reach ${host}. Either the base URL is wrong, the server is not ` +
        `running, or it does not allow requests from web pages (CORS).` +
        (local ? " For Ollama, start it with OLLAMA_ORIGINS set to this page's origin." : "");
    case "auth":
      return `${host} rejected the API key (${err.message}). Check that the key is complete, ` +
        `belongs to this provider and has credit or access to the model.`;
    case "not_found":
      return `Not found (${err.message}). Either the model ID does not exist for this key or the ` +
        `base URL is wrong. Use "Test connection" to load the models this key can use.`;
    case "rate_limit":
      return `Rate limit or quota reached (${err.message}). Wait a moment or check the account's limits.`;
    case "server":
      return `${host} had a server error (${err.message}). Try again shortly.`;
    case "refusal":
    case "empty":
      return err.message;
    default:
      return `The provider rejected the request (${err?.message || err}).`;
  }
}

// --- helpers -----------------------------------------------------------------------------------

/** Accepts a pasted full URL: strips trailing slashes and a trailing /chat/completions or /models. */
export function normalizeEndpoint(endpoint) {
  return String(endpoint || "").trim().replace(/\/+$/, "").replace(/\/(chat\/completions|models)$/, "");
}

function requireConfig({ provider, endpoint, key, model }, needModel) {
  const p = PROVIDERS[provider] ?? PROVIDERS.custom;
  if (!normalizeEndpoint(endpoint)) throw new LlmError("config", "Enter the base URL of the endpoint first.");
  if (!/^https?:\/\//.test(normalizeEndpoint(endpoint))) {
    throw new LlmError("config", "The base URL must start with http:// or https://.");
  }
  if (!key && !p.keyOptional) throw new LlmError("config", `Enter an API key for ${p.label} first.`);
  if (needModel && !model) throw new LlmError("config", "Choose a model first (\"Test connection\" loads the list).");
}

// --- OpenAI-compatible -------------------------------------------------------------------------

// Models that reject a non-default temperature (reasoning models) - remembered per session so
// only the first call pays for the retry.
const noTemperature = new Set();

function openAiHeaders(key) {
  const headers = { "Content-Type": "application/json" };
  if (key) headers.Authorization = `Bearer ${key}`;
  return headers;
}

function openAiText(data) {
  const choice = data.choices?.[0];
  const msg = choice?.message || {};
  if (msg.refusal) throw new LlmError("refusal", `The model declined this request: ${msg.refusal}`);
  let raw = msg.content;
  if (Array.isArray(raw)) raw = raw.map((part) => part?.text ?? "").join("");
  raw = raw ?? "";
  // Reasoning models behind vLLM/GPUStack/Ollama: the answer follows a <think> block, or the
  // server moves text into a separate reasoning field.
  let text = raw.replace(/<think>[\s\S]*?<\/think>/g, "").trim();
  if (!text && raw.includes("</think>")) text = raw.slice(raw.lastIndexOf("</think>") + 8).trim();
  if (!text) {
    // A server whose reasoning parser files the whole reply under "reasoning" leaves content
    // empty although the model answered - use that text instead of failing.
    const reasoning = msg.reasoning_content ?? msg.reasoning ?? "";
    text = (typeof reasoning === "string" ? reasoning : "").trim();
  }
  if (!text) {
    const fields = Object.keys(msg).filter((k) => msg[k] != null && msg[k] !== "").join(", ") || "none";
    const why = choice?.finish_reason === "length"
      ? "it used up its output tokens before answering (reasoning model with a low limit?)"
      : !choice ? "the response contains no choices (is this a chat model?)"
      : `finish reason: ${choice.finish_reason ?? "unknown"}, non-empty message fields: ${fields}`;
    throw new LlmError("empty", `The model returned no text - ${why}. ` +
      `This usually means the model is not a chat model or its server-side chat template is misconfigured. Try another model.`);
  }
  return text;
}

async function chatOpenAi(messages, { endpoint, key, model, signal }) {
  const url = `${normalizeEndpoint(endpoint)}/chat/completions`;
  const send = (withTemperature) => request(url, {
    method: "POST",
    headers: openAiHeaders(key),
    body: JSON.stringify({ model, messages, ...(withTemperature ? { temperature: 0.2 } : {}) }),
  }, signal);
  if (noTemperature.has(model)) return openAiText(await send(false));
  try {
    return openAiText(await send(true));
  } catch (err) {
    if (err.kind === "bad_request" && /temperature/i.test(err.message)) {
      noTemperature.add(model);
      return openAiText(await send(false));
    }
    throw err;
  }
}

const OPENAI_NON_CHAT = /embedding|whisper|tts|dall-e|gpt-image|audio|realtime|moderation|transcribe|davinci|babbage|sora|computer-use|rerank|guard|embed|(^|[/:])bge-|minilm|nomic/i;

async function listOpenAi({ endpoint, key, signal }) {
  const data = await request(`${normalizeEndpoint(endpoint)}/models`, { headers: openAiHeaders(key) }, signal);
  const rows = (data.data || data.models || [])
    .map((m) => ({ id: m.id || m.name, label: m.id || m.name, created: m.created || 0 }))
    .filter((m) => m.id && !OPENAI_NON_CHAT.test(m.id));
  // newest first where the server reports creation times, else alphabetical
  const dated = rows.some((m) => m.created);
  rows.sort((a, b) => (dated ? b.created - a.created : 0) || a.id.localeCompare(b.id));
  return rows.map(({ id, label }) => ({ id, label }));
}

// --- Anthropic ---------------------------------------------------------------------------------

// Models whose safety classifiers can decline a request and for which the API offers
// server-side fallbacks (beta server-side-fallback-2026-07-01).
const ANTHROPIC_FALLBACK_MODELS = /^claude-(fable-5-[12]|opus-5-5|opus-5|sonnet-5-5)$/;
const ANTHROPIC_FALLBACK_BETA = "server-side-fallback-2026-07-01";

function anthropicHeaders(key, beta) {
  return {
    "x-api-key": key,
    "anthropic-version": "2023-06-01",
    // explicit opt-in for direct browser access with a user-supplied key
    "anthropic-dangerous-direct-browser-access": "true",
    "Content-Type": "application/json",
    ...(beta ? { "anthropic-beta": beta } : {}),
  };
}

async function chatAnthropic(messages, { endpoint, key, model, signal }) {
  const system = messages.filter((m) => m.role === "system").map((m) => m.content).join("\n\n");
  const turns = messages.filter((m) => m.role !== "system");
  const url = `${normalizeEndpoint(endpoint)}/v1/messages`;
  // No sampling parameters: current Claude models reject temperature/top_p. Thinking is on by
  // default on these models and counts against max_tokens, hence the generous limit.
  const body = { model, max_tokens: 16000, system, messages: turns };
  const send = (withFallback) => request(url, {
    method: "POST",
    headers: anthropicHeaders(key, withFallback ? ANTHROPIC_FALLBACK_BETA : null),
    body: JSON.stringify(withFallback ? { ...body, fallbacks: "default" } : body),
  }, signal);

  let data;
  if (ANTHROPIC_FALLBACK_MODELS.test(model)) {
    try {
      data = await send(true);
    } catch (err) {
      // an account or gateway without the beta: retry the plain request once
      if (err.kind !== "bad_request" || !/fallback|beta/i.test(err.message)) throw err;
      data = await send(false);
    }
  } else {
    data = await send(false);
  }

  if (data.stop_reason === "refusal") {
    const category = data.stop_details?.category ? ` (${data.stop_details.category})` : "";
    throw new LlmError("refusal", `The model declined this request${category}.`);
  }
  const text = (data.content || []).filter((b) => b.type === "text").map((b) => b.text).join("").trim();
  if (!text) {
    throw new LlmError("empty", `The model returned no text (stop reason: ${data.stop_reason ?? "unknown"}).`);
  }
  return text;
}

async function listAnthropic({ endpoint, key, signal }) {
  const data = await request(`${normalizeEndpoint(endpoint)}/v1/models?limit=1000`, {
    headers: anthropicHeaders(key),
  }, signal);
  // the API returns newest first - keep that order
  return (data.data || []).map((m) => ({ id: m.id, label: m.display_name ? `${m.display_name} (${m.id})` : m.id }));
}

// --- Google Gemini -----------------------------------------------------------------------------

const GOOGLE_NON_CHAT = /embedding|aqa|imagen|veo|tts|image|live|audio|robotics|computer-use/i;

async function chatGoogle(messages, { endpoint, key, model, signal }) {
  const system = messages.filter((m) => m.role === "system").map((m) => m.content).join("\n\n");
  const contents = messages
    .filter((m) => m.role !== "system")
    .map((m) => ({ role: m.role === "assistant" ? "model" : "user", parts: [{ text: m.content }] }));
  const url = `${normalizeEndpoint(endpoint)}/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  const data = await request(url, {
    method: "POST",
    headers: { "Content-Type": "application/json", "x-goog-api-key": key },
    body: JSON.stringify({
      systemInstruction: system ? { parts: [{ text: system }] } : undefined,
      contents,
      generationConfig: { temperature: 0.2 },
    }),
  }, signal);
  if (data.promptFeedback?.blockReason) {
    throw new LlmError("refusal", `Gemini blocked the request (${data.promptFeedback.blockReason}).`);
  }
  const candidate = data.candidates?.[0];
  const text = (candidate?.content?.parts || [])
    .filter((p) => !p.thought) // thinking summaries are not part of the answer
    .map((p) => p.text || "").join("").trim();
  if (!text) {
    const reason = candidate?.finishReason ?? "unknown";
    throw new LlmError(/SAFETY|RECITATION|BLOCK|PROHIBITED/.test(reason) ? "refusal" : "empty",
      `Gemini returned no text (finish reason: ${reason}).`);
  }
  return text;
}

async function listGoogle({ endpoint, key, signal }) {
  const base = `${normalizeEndpoint(endpoint)}/v1beta/models?pageSize=1000`;
  const rows = [];
  let pageToken = "";
  for (let page = 0; page < 5; page++) {
    const data = await request(base + (pageToken ? `&pageToken=${encodeURIComponent(pageToken)}` : ""), {
      headers: { "x-goog-api-key": key },
    }, signal);
    rows.push(...(data.models || []));
    pageToken = data.nextPageToken || "";
    if (!pageToken) break;
  }
  return rows
    .filter((m) => (m.supportedGenerationMethods || []).includes("generateContent"))
    .map((m) => ({ id: m.name.replace(/^models\//, ""), label: m.displayName }))
    .filter((m) => !GOOGLE_NON_CHAT.test(m.id))
    .map((m) => ({ id: m.id, label: m.label && m.label !== m.id ? `${m.label} (${m.id})` : m.id }))
    .sort((a, b) => b.id.localeCompare(a.id, undefined, { numeric: true }));
}

// --- public API --------------------------------------------------------------------------------

function kindOf(provider) {
  return (PROVIDERS[provider] ?? PROVIDERS.custom).kind;
}

/** Sends a chat and returns the assistant's text. Throws LlmError. */
export async function chat(messages, config) {
  requireConfig(config, true);
  const kind = kindOf(config.provider);
  if (kind === "anthropic") return chatAnthropic(messages, config);
  if (kind === "google") return chatGoogle(messages, config);
  return chatOpenAi(messages, config);
}

/**
 * Lists the chat models the key can use, so nobody has to guess model IDs.
 * Returns [{id, label}], best default first where the provider reports an order.
 */
export async function listModels(config) {
  requireConfig(config, false);
  const kind = kindOf(config.provider);
  if (kind === "anthropic") return listAnthropic(config);
  if (kind === "google") return listGoogle(config);
  return listOpenAi(config);
}

/**
 * Check of key, endpoint and model. Step 1 lists the models (proves URL, CORS and key). Step 2
 * runs only when a model is chosen: a one-line chat proves that this model answers. A model
 * is never picked automatically.
 * Returns {models, model, tested, reply, ms, listError}; throws LlmError.
 */
export async function testConnection(config) {
  requireConfig(config, false);
  let models = [];
  let listError = null;
  try {
    models = await listModels(config);
  } catch (err) {
    // key, URL and CORS problems are final; a server without a /models route is not
    if (["auth", "network", "aborted", "config"].includes(err.kind)) throw err;
    if (!config.model) {
      throw new LlmError("config", `The endpoint offers no model list (${err.message}). Choose ` +
        `"Other (type a model ID)" in the model field, enter the model ID and test again.`);
    }
    listError = err;
  }
  const model = config.model || "";
  if (!model) return { models, model, tested: false, reply: "", ms: 0, listError };
  const started = performance.now();
  const reply = await chat(
    [{ role: "user", content: "Connection test. Reply with the single word OK." }],
    { ...config, model },
  );
  return { models, model, tested: true, reply: reply.slice(0, 80), ms: Math.round(performance.now() - started), listError };
}
