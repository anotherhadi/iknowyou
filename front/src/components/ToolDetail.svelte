<script>
  import { onMount } from "svelte";
  import { Save, Trash2, AlertTriangle, Package } from "@lucide/svelte";
    import ToolIcon from "./comps/ToolIcon.svelte";

  let { name = null } = $props();

  let resolvedName = $state("");
  let tool = $state(null);
  let error = $state("");
  let edits = $state({});
  let saving = $state(false);
  let msg = $state(null);
  let hasGlobalConfig = $state(false);
  let configReadonly = $state(false);

  onMount(async () => {
    resolvedName = name ?? window.location.pathname.replace(/^\/tools\//, "").replace(/\/$/, "");
    try {
      const [toolRes, cfgRes] = await Promise.all([
        fetch(`/api/tools/${encodeURIComponent(resolvedName)}`),
        fetch("/api/config"),
      ]);
      if (!toolRes.ok) {
        const body = await toolRes.json().catch(() => ({}));
        throw new Error(body.error || `HTTP ${toolRes.status}`);
      }
      tool = await toolRes.json();
      const cfg = cfgRes.ok ? await cfgRes.json() : { tools: {} };
      configReadonly = cfg.readonly ?? false;
      const curMap = cfg.tools?.[resolvedName] ?? {};
      hasGlobalConfig = !!cfg.tools?.[resolvedName];

      const next = {};
      for (const f of tool.config_fields ?? []) {
        const saved = curMap[f.name];
        next[f.name] = saved !== undefined && saved !== null
          ? saved
          : (f.value !== undefined && f.value !== null ? f.value : (f.default ?? defaultForType(f.type)));
      }
      edits = next;
    } catch (e) {
      error = e.message;
    }
  });

  function defaultForType(type) {
    if (type === "bool") return false;
    if (type === "int" || type === "float") return 0;
    return "";
  }

  async function save() {
    saving = true;
    msg = null;
    try {
      const res = await fetch(`/api/config/tools/${encodeURIComponent(resolvedName)}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(edits),
      });
      if (!res.ok)
        throw new Error((await res.json().catch(() => ({}))).error || `HTTP ${res.status}`);
      hasGlobalConfig = true;
      msg = { ok: true, text: "Saved" };
    } catch (e) {
      msg = { ok: false, text: e.message };
    } finally {
      saving = false;
      setTimeout(() => (msg = null), 3000);
    }
  }

  async function clearConfig() {
    if (!confirm(`Clear global config for "${resolvedName}"?`)) return;
    try {
      await fetch(`/api/config/tools/${encodeURIComponent(resolvedName)}`, { method: "DELETE" });
      hasGlobalConfig = false;
      const next = {};
      for (const f of tool.config_fields ?? []) next[f.name] = f.default ?? defaultForType(f.type);
      edits = next;
      msg = { ok: true, text: "Cleared" };
    } catch (e) {
      msg = { ok: false, text: e.message };
    } finally {
      setTimeout(() => (msg = null), 3000);
    }
  }
</script>

{#if error}
  <div class="alert alert-error gap-3"><AlertTriangle size={18} class="shrink-0" />{error}</div>

{:else if !tool}
  <div class="flex justify-center py-16">
    <span class="loading loading-spinner loading-lg"></span>
  </div>

{:else}
  <div class="flex flex-col gap-6 max-w-2xl">

    {#if tool.available === false}
      <div class="alert alert-error gap-3">
        <AlertTriangle size={18} class="shrink-0" />
        <div>
          <p class="font-semibold text-sm">Tool unavailable</p>
          {#if tool.unavailable_reason}
            <p class="text-sm opacity-80">{tool.unavailable_reason}</p>
          {/if}
        </div>
      </div>
    {/if}

    <div class="flex items-start justify-between gap-4 flex-wrap">
      <div class="flex items-center gap-3">
        <ToolIcon iconName={tool.icon} size={32} />
        <div class="pl-4">
          <h1 class="text-2xl sm:text-3xl font-bold mb-1">{tool.name}</h1>
          {#if tool.description}
            <p class="text-base-content/60">{tool.description}</p>
          {/if}
        </div>
      </div>
      {#if tool.link}
        <a href={tool.link} target="_blank" rel="noopener noreferrer" class="btn btn-ghost btn-sm gap-1">
          ↗ source
        </a>
      {/if}
    </div>

    <div class="card bg-base-200">
      <div class="card-body gap-3 p-4">
        <h2 class="text-xs uppercase tracking-widest text-base-content/50">Accepted input types</h2>
        <div class="flex flex-wrap gap-2">
          {#each tool.input_types as t}
            <span class="badge badge-outline border-base-content/20">{t}</span>
          {/each}
        </div>
      </div>
    </div>

    {#if tool.dependencies?.length > 0}
      <div class="card bg-base-200">
        <div class="card-body gap-3 p-4">
          <h2 class="text-xs uppercase tracking-widest text-base-content/50 flex items-center gap-2">
            <Package size={13} /> External dependencies
          </h2>
          <ul class="flex flex-col gap-1">
            {#each tool.dependencies as dep}
              <li class="flex items-center gap-2">
                <span class="font-mono text-sm bg-base-300 px-2 py-0.5 rounded">{dep}</span>
                <span class="text-xs text-base-content/40">must be in <code>$PATH</code></span>
              </li>
            {/each}
          </ul>
        </div>
      </div>
    {/if}

    {#if tool.config_fields?.length > 0}
      <div class="card bg-base-200">
        <div class="card-body gap-4 p-4">
          <div class="flex items-center justify-between flex-wrap gap-2">
            <div class="flex items-center gap-2">
              <h2 class="text-xs uppercase tracking-widest text-base-content/50">Global config</h2>
              {#if hasGlobalConfig}
                <span class="badge badge-outline badge-xs">configured</span>
              {/if}
              {#if configReadonly}
                <span class="badge badge-ghost badge-xs">read-only</span>
              {/if}
            </div>
            {#if msg}
              <span class="text-xs {msg.ok ? 'text-success' : 'text-error'}">{msg.text}</span>
            {/if}
          </div>

          {#each tool.config_fields as field}
            <div class="flex flex-col gap-1">
              <div class="flex items-center gap-2 flex-wrap">
                <span class="font-mono font-semibold text-sm">{field.name}</span>
                <span class="badge badge-ghost badge-xs">{field.type}</span>
                {#if field.required}
                  <span class="badge badge-error badge-xs">required</span>
                {/if}
              </div>
              {#if field.description}
                <p class="text-sm text-base-content/60">{field.description}</p>
              {/if}
              <div class="text-xs text-base-content/40 font-mono mb-1">
                default: {field.default ?? "-"}
              </div>

              {#if field.type === "bool"}
                <label class="flex items-center gap-2 cursor-pointer">
                  <input
                    type="checkbox"
                    class="toggle toggle-sm toggle-primary"
                    bind:checked={edits[field.name]}
                    disabled={configReadonly}
                  />
                  <span class="text-sm text-base-content/50">
                    {edits[field.name] ? "enabled" : "disabled"}
                  </span>
                </label>
              {:else if field.type === "int"}
                <input
                  type="number"
                  step="1"
                  class="input input-bordered input-sm font-mono w-full max-w-48"
                  bind:value={edits[field.name]}
                />
              {:else if field.type === "float"}
                <input
                  type="number"
                  step="any"
                  class="input input-bordered input-sm font-mono w-full max-w-48"
                  bind:value={edits[field.name]}
                />
              {:else if field.type === "enum"}
                <select
                  class="select select-bordered select-sm font-mono w-full max-w-xs"
                  bind:value={edits[field.name]}
                >
                  {#each field.options as opt}
                    <option value={opt}>{opt}</option>
                  {/each}
                </select>
              {:else}
                <input
                  type="text"
                  class="input input-bordered input-sm font-mono w-full max-w-xs"
                  bind:value={edits[field.name]}
                />
              {/if}
            </div>
          {/each}

          {#if !configReadonly}
            <div class="flex gap-2 pt-1 flex-wrap">
              <button
                class="btn btn-primary btn-sm gap-1"
                onclick={save}
                disabled={saving}
              >
                {#if saving}
                  <span class="loading loading-spinner loading-xs"></span>
                {:else}
                  <Save size={14} />
                {/if}
                Save
              </button>
              {#if hasGlobalConfig}
                <button class="btn btn-ghost btn-sm gap-1 text-error" onclick={clearConfig}>
                  <Trash2 size={14} /> Reset to defaults
                </button>
              {/if}
            </div>
          {/if}
        </div>
      </div>
    {/if}

  </div>
{/if}
