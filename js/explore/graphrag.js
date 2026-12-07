/**
 * Phase 7b.4: GraphRAG retrieval orchestration, entirely client-side.
 *   1. Query -> embedding search (search.js) -> top-k letters.
 *   2. Graph expansion per hit: sharedMentions + correspondenceContext (graph-core.js).
 *   3. Context assembly: hits + expanded candidates, capped, embedding score primary + graph
 *      evidence as a tie-break/bonus note.
 *   4. Default: retrieval-only display (no LLM call, no key needed) - the assembled, cited
 *      context IS the deliverable.
 *   5. LLM-orchestrated research chat (user-supplied key): agent.js runs the full GraphRAG
 *      agent loop - the LLM formulates semantic + SPARQL + graph queries itself and
 *      synthesizes a cited answer; llm-providers.js supports Anthropic, OpenAI, Gemini, a
 *      local Ollama and any OpenAI-compatible endpoint. The settings panel tests the
 *      connection and fills the model dropdown from the provider's model list.
 *      The retrieval-only pipeline above stays as the keyless path.
 */
import { buildIndex, correspondenceContext, sharedMentions } from "./graph-core.js";
import { search } from "./search.js";
// agent.js imports loadGraphIndex from this module in turn - a benign cycle, since both
// modules only reference each other's exports at call time, never during module evaluation.
import { runAgent } from "./agent.js";
import { ENDPOINT_PRESETS, PROVIDERS, explainError, normalizeEndpoint, testConnection } from "./llm-providers.js";
import { renderMarkdown } from "./md.js";

let graphIndexCache = null;

/** Cached graph index over json/explore/graph.json - shared with the agent (agent.js). */
export async function loadGraphIndex() {
  if (graphIndexCache) return graphIndexCache;
  const graphJson = await (await fetch("../json/explore/graph.json")).json();
  graphIndexCache = buildIndex(graphJson);
  return graphIndexCache;
}

/** Runs the full GraphRAG retrieval pipeline; returns a structured, citable context object. */
export async function graphragRetrieve(query, { topK = 5, maxContext = 15, onProgress } = {}) {
  onProgress?.("Embedding search...");
  const hits = await search(query, { topK, onProgress });
  const index = await loadGraphIndex();

  const context = new Map(); // id -> { id, source: "embedding"|"graph", score?, reasons: [] }
  for (const hit of hits) {
    context.set(hit.id, { id: hit.id, score: hit.score, reasons: ["Embedding match"], meta: hit });
  }

  for (const hit of hits) {
    if (!index.nodesByKey.has(hit.id)) continue;

    for (const shared of sharedMentions(index, hit.id, 2)) {
      const reason = `Shares ${shared.sharedCount} mentions with hit ${hit.id}`;
      if (context.has(shared.id)) {
        context.get(shared.id).reasons.push(reason);
      } else if (context.size < maxContext) {
        context.set(shared.id, { id: shared.id, score: null, reasons: [reason] });
      }
    }

    for (const related of correspondenceContext(index, hit.id, 90)) {
      const reason = `In the correspondence context of ${hit.id} (${related.daysApart} days apart)`;
      if (context.has(related.id)) {
        context.get(related.id).reasons.push(reason);
      } else if (context.size < maxContext) {
        context.set(related.id, { id: related.id, score: null, reasons: [reason] });
      }
    }
  }

  const ranked = [...context.values()].sort((a, b) => {
    if (a.score != null && b.score != null) return b.score - a.score;
    if (a.score != null) return -1;
    if (b.score != null) return 1;
    return b.reasons.length - a.reasons.length;
  });

  return { query, results: ranked.slice(0, maxContext) };
}

function renderContext(contextResult, container) {
  container.innerHTML = "";
  if (contextResult.results.length === 0) {
    container.innerHTML = '<p class="status">No results.</p>';
    return;
  }
  for (const item of contextResult.results) {
    const div = document.createElement("div");
    div.className = "rag-card";
    const scoreLabel = item.score != null ? `<span class="score">${item.score.toFixed(3)}</span>` : "";
    div.innerHTML = `
      ${scoreLabel}
      <a href="letters/${item.id}.html" target="_blank"><strong>${item.id}</strong></a>
      ${item.meta ? `<div class="meta">${item.meta.date || ""} - ${item.meta.sender || "?"} &rarr; ${item.meta.recipient || "?"}</div>` : ""}
      ${item.meta?.incipit ? `<p>${item.meta.incipit}</p>` : ""}
      <ul>${item.reasons.map((r) => `<li>${r}</li>`).join("")}</ul>
    `;
    container.appendChild(div);
  }
}

// --- optional LLM step (copy-prompt for any chat model) --------------------------------

const MAX_TEXT_CHARS = 2500; // per letter, keeps 15-letter contexts well inside typical limits

/** Builds the full RAG prompt from the retrieval context, pulling letter texts from the graph. */
async function buildPrompt(contextResult) {
  const index = await loadGraphIndex();
  const blocks = contextResult.results.map((item) => {
    const attrs = index.nodesByKey.get(item.id)?.attributes || {};
    const text = (attrs.text || "").slice(0, MAX_TEXT_CHARS);
    return [
      `[${item.id}] ${attrs.date || "undated"} - ${item.meta?.sender || "?"} an ${item.meta?.recipient || "?"}`,
      `Retrieval-Begruendung: ${item.reasons.join("; ")}`,
      text ? `Text:\n${text}` : "(kein Volltext verfuegbar - nur Registermetadaten)",
    ].join("\n");
  });
  const system =
    "Du bist Assistent fuer die digitale Edition der Korrespondenz Joseph von Lassbergs " +
    "(1770-1855). Beantworte die Frage AUSSCHLIESSLICH auf Grundlage der folgenden Briefe. " +
    "Zitiere jede Aussage mit der Brief-ID in eckigen Klammern, z.B. [lassberg-letter-0952]. " +
    "Wenn die Briefe die Frage nicht beantworten, sage das ausdruecklich.";
  const user = `Frage: ${contextResult.query}\n\nBriefe:\n\n${blocks.join("\n\n---\n\n")}`;
  return { system, user };
}

// --- LLM-orchestrated research chat (agent.js) --------------------------------------------------

let letterPageIds = null; // IDs of full-text letters (they have html/letters/ pages)

async function loadLetterPageIds() {
  if (letterPageIds) return letterPageIds;
  try {
    const index = await (await fetch("../json/explore/letters_index.json")).json();
    letterPageIds = new Set(index.map((e) => e.id));
  } catch {
    letterPageIds = new Set();
  }
  return letterPageIds;
}

function chatBubble(role, text) {
  const div = document.createElement("div");
  div.className = `chat-msg ${role}`;
  if (role === "assistant") {
    // safe renderer: escapes everything first, then whitelisted markdown + letter-ID links
    div.appendChild(renderMarkdown(text, letterPageIds || new Set()));
  } else {
    div.textContent = text; // user input / errors stay plain text
  }
  return div;
}

function initAgentChat() {
  const $ = (id) => document.getElementById(id);
  const providerSelect = $("agent-provider");
  if (!providerSelect) return;
  const keyInput = $("agent-key");
  const keyToggle = $("agent-key-toggle");
  const keyLink = $("agent-key-link");
  const modelSelect = $("agent-model-select");
  const modelInput = $("agent-model");
  const endpointInput = $("agent-endpoint");
  const endpointRow = $("agent-endpoint-row");
  const providerNote = $("agent-provider-note");
  const connStatus = $("agent-conn-status");
  const settings = $("llm-settings");
  const dot = $("llm-dot");
  const summary = $("llm-summary");
  const testBtn = $("agent-test-btn");
  const forgetBtn = $("agent-forget-btn");
  const log = $("agent-log");
  const form = $("agent-form");
  const input = $("agent-input");
  const send = $("agent-send");
  const stop = $("agent-stop");
  const clear = $("agent-clear");
  const OTHER = "__other__";

  const store = {
    get: (name, provider = providerSelect.value) => localStorage.getItem(`llm_${name}_${provider}`) || "",
    set: (name, value, provider = providerSelect.value) => {
      if (value) localStorage.setItem(`llm_${name}_${provider}`, value);
      else localStorage.removeItem(`llm_${name}_${provider}`);
    },
  };
  const provider = () => PROVIDERS[providerSelect.value];
  const currentModel = () => (modelSelect.value === OTHER ? modelInput.value.trim() : modelSelect.value);
  const currentConfig = () => ({
    provider: providerSelect.value,
    key: keyInput.value.trim(),
    model: currentModel(),
    endpoint: normalizeEndpoint(provider().editableEndpoint ? endpointInput.value : provider().endpoint),
  });

  for (const [id, p] of Object.entries(PROVIDERS)) providerSelect.add(new Option(p.label, id));
  const presets = $("agent-endpoint-presets");
  for (const preset of ENDPOINT_PRESETS) presets.appendChild(new Option(preset.label, preset.url));

  let listed = false; // model list loaded with the current key/endpoint in this session

  /** state: idle | busy | ok | choose | error */
  function setStatus(state, text) {
    dot.dataset.state = state;
    connStatus.dataset.state = state;
    connStatus.textContent = text || "";
    const model = currentModel();
    summary.textContent = {
      ok: `${provider().label} · ${model} · connected`,
      error: `${provider().label} · connection failed`,
      busy: `${provider().label} · testing…`,
      choose: `${provider().label} · key works · choose a model`,
      idle: `${provider().label}${model ? ` · ${model}` : ""} · not tested`,
    }[state];
  }

  /** Fills the model dropdown from a list of {id, label}; keeps a manual entry reachable. */
  function fillModels(models, selected) {
    modelSelect.textContent = "";
    if (!selected) {
      modelSelect.add(new Option(models.length ? "choose a model…" : "click “Test connection” to load models", ""));
    }
    for (const m of models) modelSelect.add(new Option(m.label, m.id));
    if (selected && !models.some((m) => m.id === selected)) modelSelect.add(new Option(selected, selected));
    modelSelect.add(new Option("Other (type a model ID)…", OTHER));
    modelSelect.value = selected || "";
    modelInput.hidden = true;
  }

  function applyProvider() {
    const p = provider();
    keyInput.value = store.get("key");
    keyInput.placeholder = p.keyHint || "API key";
    keyInput.type = "password";
    keyToggle.textContent = "show";
    keyLink.hidden = !p.keyUrl;
    if (p.keyUrl) keyLink.href = p.keyUrl;
    endpointRow.hidden = !p.editableEndpoint;
    endpointInput.value = store.get("endpoint") || p.endpoint;
    providerNote.textContent = p.note || "";
    let cached = [];
    try { cached = JSON.parse(store.get("models") || "[]"); } catch { /* ignore a corrupt cache */ }
    fillModels(cached, store.get("model"));
    listed = false;
    setStatus("idle", "");
  }

  const storedProvider = localStorage.getItem("llm_provider");
  providerSelect.value = PROVIDERS[storedProvider] ? storedProvider : "anthropic"; // e.g. the removed "saia"
  applyProvider();

  providerSelect.addEventListener("change", () => {
    localStorage.setItem("llm_provider", providerSelect.value);
    applyProvider();
    settings.open = true;
  });
  keyInput.addEventListener("input", () => { store.set("key", keyInput.value.trim()); listed = false; setStatus("idle", ""); });
  endpointInput.addEventListener("change", () => {
    endpointInput.value = normalizeEndpoint(endpointInput.value);
    store.set("endpoint", endpointInput.value);
    store.set("models", ""); // another server, another model list
    fillModels([], "");
    listed = false;
    setStatus("idle", "");
  });
  // Choosing a model after the list was loaded checks that model right away.
  modelSelect.addEventListener("change", () => {
    modelInput.hidden = modelSelect.value !== OTHER;
    if (modelSelect.value === OTHER) { modelInput.focus(); setStatus("idle", ""); return; }
    store.set("model", modelSelect.value);
    if (listed && modelSelect.value) runTest();
    else setStatus("idle", "");
  });
  modelInput.addEventListener("change", () => {
    store.set("model", modelInput.value.trim());
    if (listed && modelInput.value.trim()) runTest();
    else setStatus("idle", "");
  });
  keyToggle.addEventListener("click", () => {
    const show = keyInput.type === "password";
    keyInput.type = show ? "text" : "password";
    keyToggle.textContent = show ? "hide" : "show";
  });
  forgetBtn.addEventListener("click", () => {
    for (const name of ["key", "model", "endpoint", "models"]) store.set(name, "");
    applyProvider();
    setStatus("idle", "Stored key and settings for this provider were deleted from this browser.");
  });

  async function runTest() {
    const config = currentConfig();
    testBtn.disabled = true;
    setStatus("busy", config.model ? `Testing ${config.model}…` : "Loading the model list…");
    try {
      const result = await testConnection(config);
      listed = true;
      if (result.models.length) {
        store.set("models", JSON.stringify(result.models));
        if (modelSelect.value !== OTHER) fillModels(result.models, result.model);
      }
      const count = result.models.length
        ? `${result.models.length} models available.`
        : "The endpoint offers no model list.";
      if (result.tested) {
        setStatus("ok", `Connected. ${count} ${result.model} answered in ${(result.ms / 1000).toFixed(1)} s.`);
        settings.open = false;
      } else {
        setStatus("choose", `Key and endpoint work. ${count} Choose a model, it is tested as soon as you select it.`);
        settings.open = true;
        modelSelect.focus();
      }
    } catch (err) {
      setStatus("error", explainError(err, config));
      settings.open = true;
    } finally {
      testBtn.disabled = false;
    }
  }
  testBtn.addEventListener("click", runTest);

  let history = []; // prior Q&A pairs, passed back to the model each turn
  let abort = null;

  stop.addEventListener("click", () => abort?.abort());
  clear.addEventListener("click", () => {
    abort?.abort();
    history = [];
    log.textContent = "";
    log.hidden = true;
    clear.hidden = true;
  });

  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    const question = input.value.trim();
    if (!question || abort) return;
    const llmConfig = currentConfig();
    if ((!llmConfig.key && !provider().keyOptional) || !llmConfig.model || !llmConfig.endpoint) {
      settings.open = true;
      setStatus("error", !llmConfig.model
        ? "Choose a model first. “Test connection” loads the models your key can use."
        : !llmConfig.endpoint ? "Enter the base URL of the endpoint first."
        : `Enter an API key for ${provider().label} first.`);
      return;
    }
    abort = new AbortController();
    llmConfig.signal = abort.signal;
    input.value = "";
    send.disabled = true;
    stop.hidden = false;
    clear.hidden = false;
    log.hidden = false;
    await loadLetterPageIds(); // so answer citations can link to existing letter pages
    log.appendChild(chatBubble("user", question));

    const trace = document.createElement("div");
    trace.className = "agent-trace";
    const working = document.createElement("div");
    working.className = "agent-step agent-working";
    working.textContent = `${llmConfig.model} is working…`;
    trace.appendChild(working);
    log.appendChild(trace);
    log.scrollTop = log.scrollHeight;

    try {
      for await (const event of runAgent(question, history, llmConfig)) {
        if (event.type === "tool_call") {
          const step = document.createElement("div");
          step.className = "agent-step";
          step.textContent = `→ ${event.name}(${JSON.stringify(event.args)})`;
          trace.insertBefore(step, working);
        } else if (event.type === "tool_result") {
          const last = working.previousElementSibling;
          if (last) last.textContent += `  ✓ ${event.preview.length < event.size ? event.preview + "…" : event.preview}`;
        } else if (event.type === "answer") {
          log.appendChild(chatBubble("assistant", event.text));
          history.push({ role: "user", content: question });
          history.push({ role: "assistant", content: event.text });
        } else if (event.type === "error") {
          const aborted = event.error?.kind === "aborted";
          log.appendChild(chatBubble("error", aborted ? "Stopped." : explainError(event.error ?? event, llmConfig)));
          if (!aborted && ["auth", "network", "not_found", "config"].includes(event.error?.kind)) {
            setStatus("error", explainError(event.error, llmConfig));
            settings.open = true;
          }
        }
        log.scrollTop = log.scrollHeight;
      }
    } finally {
      working.remove();
      abort = null;
      send.disabled = false;
      stop.hidden = true;
    }
  });
}

export function initGraphRagUI() {
  const form = document.getElementById("graphrag-form");
  const input = document.getElementById("graphrag-input");
  const status = document.getElementById("graphrag-status");
  const results = document.getElementById("graphrag-results");
  const button = document.getElementById("graphrag-button");
  const copyButton = document.getElementById("graphrag-copy");

  let lastContext = null;

  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    const query = input.value.trim();
    if (!query) return;
    button.disabled = true;
    status.textContent = "";
    try {
      const contextResult = await graphragRetrieve(query, {
        onProgress: (msg) => { status.textContent = msg; },
      });
      status.textContent = `${contextResult.results.length} letters in context (retrieval-only mode).`;
      renderContext(contextResult, results);
      lastContext = contextResult;
      if (copyButton) {
        copyButton.disabled = false;
        copyButton.title = "";
      }
    } catch (err) {
      status.textContent = `Error: ${err.message}`;
      console.error(err);
    } finally {
      button.disabled = false;
    }
  });

  copyButton?.addEventListener("click", async () => {
    if (!lastContext) return;
    const { system, user } = await buildPrompt(lastContext);
    await navigator.clipboard.writeText(`${system}\n\n${user}`);
    copyButton.textContent = "copied!";
    setTimeout(() => { copyButton.textContent = "copy-prompt"; }, 2000);
  });

  initAgentChat();
}
