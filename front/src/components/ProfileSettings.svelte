<script>
  import { onMount } from "svelte";
  import { Plus, Trash2, Save, ChevronRight, X, Lock, AlertTriangle } from "@lucide/svelte";
  import Select from "./comps/Select.svelte";
  import Badge from "./comps/Badge.svelte";
  import InfoTip from "./comps/InfoTip.svelte";

  let tools = $state([]);
  let profiles = $state([]);
  let loading = $state(true);
  let error = $state("");
  let configReadonly = $state(false);

  let selectedProfile = $state(null);
  let profileDetail = $state(null);
  let profileLoading = $state(false);

  let notesEdit = $state("");
  let enabledEdit = $state([]);
  let disabledEdit = $state([]);
  let rulesSaving = $state(false);
  let rulesMsg = $state(null);

  let overrideEdits = $state({});
  let overrideSaving = $state({});
  let overrideMsg = $state({});

  let showNewProfile = $state(false);
  let newName = $state("");
  let newProfileSaving = $state(false);
  let newProfileError = $state("");

  let overrideToolNames = $derived(Object.keys(profileDetail?.tools ?? {}));
  let configurableTools = $derived(tools.filter((t) => t.config_fields?.length > 0));
  let availableForOverride = $derived(configurableTools.filter((t) => !overrideToolNames.includes(t.name)));
  let allToolNames = $derived(tools.map((t) => t.name));
  let isReadonly = $derived((profileDetail?.readonly ?? false) || configReadonly);

  onMount(loadAll);

  async function loadAll() {
    loading = true;
    error = "";
    try {
      const [tr, pr, cr] = await Promise.all([
        fetch("/api/tools"),
        fetch("/api/config/profiles"),
        fetch("/api/config"),
      ]);
      if (!tr.ok) throw new Error(`HTTP ${tr.status}`);
      if (!pr.ok) throw new Error(`HTTP ${pr.status}`);
      tools = await tr.json();
      profiles = await pr.json();
      if (cr.ok) {
        const cfg = await cr.json();
        configReadonly = cfg.readonly ?? false;
      }
      if (!selectedProfile && profiles.length > 0) {
        const def = profiles.find((p) => p.name === "default");
        await selectProfile(def ? "default" : profiles[0].name);
      }
    } catch (e) {
      error = e.message;
    } finally {
      loading = false;
    }
  }

  async function selectProfile(name) {
    selectedProfile = name;
    profileLoading = true;
    profileDetail = null;
    overrideEdits = {};
    overrideSaving = {};
    overrideMsg = {};
    rulesMsg = null;
    try {
      const res = await fetch(`/api/config/profiles/${encodeURIComponent(name)}`);
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      profileDetail = await res.json();
      notesEdit = profileDetail.notes ?? "";
      enabledEdit = [...(profileDetail.enabled ?? [])];
      disabledEdit = [...(profileDetail.disabled ?? [])];
      const nextEdits = {};
      for (const [toolName, toolConf] of Object.entries(profileDetail.tools ?? {})) {
        const tool = tools.find((t) => t.name === toolName);
        if (!tool?.config_fields?.length) continue;
        nextEdits[toolName] = {};
        for (const f of tool.config_fields) {
          nextEdits[toolName][f.name] =
            toolConf?.[f.name] !== undefined ? toolConf[f.name] : (f.default ?? "");
        }
      }
      overrideEdits = nextEdits;
    } catch (e) {
      error = e.message;
    } finally {
      profileLoading = false;
    }
  }

  function validateNewName(name) {
    if (!name) return "Name is required";
    if (!/^[a-z0-9-]+$/.test(name)) return "Only lowercase letters (a-z), digits (0-9), and hyphens (-) are allowed";
    return "";
  }

  async function createProfile() {
    const name = newName.trim();
    const nameError = validateNewName(name);
    if (nameError) { newProfileError = nameError; return; }
    newProfileSaving = true;
    newProfileError = "";
    try {
      const res = await fetch("/api/config/profiles", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ name }),
      });
      if (!res.ok)
        throw new Error((await res.json().catch(() => ({}))).error || `HTTP ${res.status}`);
      showNewProfile = false;
      newName = "";
      await loadAll();
      await selectProfile(name);
    } catch (e) {
      newProfileError = e.message;
    } finally {
      newProfileSaving = false;
    }
  }

  async function deleteProfile(name) {
    if (!confirm(`Delete profile "${name}"?`)) return;
    try {
      await fetch(`/api/config/profiles/${encodeURIComponent(name)}`, { method: "DELETE" });
      if (selectedProfile === name) {
        selectedProfile = null;
        profileDetail = null;
      }
      await loadAll();
    } catch (e) {
      error = e.message;
    }
  }

  async function saveRules() {
    rulesSaving = true;
    rulesMsg = null;
    try {
      const res = await fetch(`/api/config/profiles/${encodeURIComponent(selectedProfile)}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ enabled: enabledEdit, disabled: disabledEdit, notes: notesEdit }),
      });
      if (!res.ok)
        throw new Error((await res.json().catch(() => ({}))).error || `HTTP ${res.status}`);
      rulesMsg = { ok: true, text: "Saved" };
      setTimeout(() => (rulesMsg = null), 3000);
      await selectProfile(selectedProfile);
    } catch (e) {
      rulesMsg = { ok: false, text: e.message };
    } finally {
      rulesSaving = false;
    }
  }

  async function saveOverride(toolName) {
    const tool = tools.find((t) => t.name === toolName);
    for (const f of tool?.config_fields ?? []) {
      if (f.required) {
        const v = overrideEdits[toolName]?.[f.name];
        if (v === undefined || v === null || v === "") {
          flashOverride(toolName, { ok: false, text: `"${f.name}" is required` });
          return;
        }
      }
    }

    overrideSaving = { ...overrideSaving, [toolName]: true };
    overrideMsg = { ...overrideMsg, [toolName]: null };
    try {
      const res = await fetch(
        `/api/config/profiles/${encodeURIComponent(selectedProfile)}/tools/${encodeURIComponent(toolName)}`,
        {
          method: "PATCH",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(overrideEdits[toolName]),
        }
      );
      if (!res.ok)
        throw new Error((await res.json().catch(() => ({}))).error || `HTTP ${res.status}`);
      flashOverride(toolName, { ok: true, text: "Saved" });
    } catch (e) {
      flashOverride(toolName, { ok: false, text: e.message });
    } finally {
      overrideSaving = { ...overrideSaving, [toolName]: false };
    }
  }

  async function deleteOverride(toolName) {
    if (!confirm(`Remove "${toolName}" override from "${selectedProfile}"?`)) return;
    try {
      await fetch(
        `/api/config/profiles/${encodeURIComponent(selectedProfile)}/tools/${encodeURIComponent(toolName)}`,
        { method: "DELETE" }
      );
      await selectProfile(selectedProfile);
    } catch (e) {
      error = e.message;
    }
  }

  function addOverrideFor(toolName) {
    if (!toolName) return;
    const tool = tools.find((t) => t.name === toolName);
    if (!tool) return;
    const toolEdits = {};
    for (const f of tool.config_fields ?? []) toolEdits[f.name] = f.default ?? "";
    overrideEdits = { ...overrideEdits, [toolName]: toolEdits };
    profileDetail = {
      ...profileDetail,
      tools: { ...(profileDetail.tools ?? {}), [toolName]: {} },
    };
  }

  function flashOverride(toolName, val) {
    overrideMsg = { ...overrideMsg, [toolName]: val };
    setTimeout(() => {
      overrideMsg = { ...overrideMsg, [toolName]: null };
    }, 3000);
  }
</script>

{#if loading}
  <div class="flex justify-center py-16">
    <span class="loading loading-spinner loading-lg"></span>
  </div>
{:else if error}
  <div class="alert alert-error gap-3"><AlertTriangle size={18} class="shrink-0" />{error}</div>
{:else}
  <div class="flex flex-col md:flex-row gap-0 items-start">

    <div class="w-full md:w-52 shrink-0 flex flex-col gap-1 border-b border-base-300 pb-4 mb-4 md:border-b-0 md:border-r md:pb-0 md:mb-0 md:pr-4 md:mr-4">
      <div class="flex items-center justify-between mb-2">
        <span class="text-xs uppercase tracking-widest text-base-content/50">Profiles</span>
        {#if !configReadonly}
          <button
            class="btn btn-ghost btn-xs"
            onclick={() => { showNewProfile = !showNewProfile; newName = ""; newProfileError = ""; }}
          >
            <Plus size={14} />
          </button>
        {/if}
      </div>

      {#if showNewProfile && !configReadonly}
        <div class="flex flex-col gap-2 p-3 bg-base-300 rounded-box mb-1">
          <input
            type="text"
            class="input input-bordered input-sm w-full {newProfileError && !/^[a-z0-9-]*$/.test(newName) ? 'input-error' : ''}"
            placeholder="profile-name"
            bind:value={newName}
            onkeydown={(e) => e.key === "Enter" && createProfile()}
          />
          {#if newProfileError}
            <p class="text-xs text-error">{newProfileError}</p>
          {/if}
          <button
            class="btn btn-primary btn-xs w-full"
            onclick={createProfile}
            disabled={newProfileSaving || !newName.trim()}
          >
            {#if newProfileSaving}
              <span class="loading loading-spinner loading-xs"></span>
            {:else}
              Create
            {/if}
          </button>
        </div>
      {/if}

      {#each profiles as p}
        <div class="flex items-center gap-1 group">
          <button
            class="flex-1 btn btn-sm {selectedProfile === p.name ? 'btn-primary' : 'btn-ghost'} justify-start gap-1 truncate"
            onclick={() => selectProfile(p.name)}
          >
            {#if selectedProfile === p.name}
              <ChevronRight size={14} class="shrink-0" />
            {/if}
            {#if p.readonly}
              <Lock size={10} class="shrink-0 opacity-50" />
            {/if}
            {p.name}
          </button>
          {#if !p.readonly}
            <button
              class="btn btn-ghost btn-xs text-error opacity-0 group-hover:opacity-100 transition-opacity shrink-0"
              onclick={() => deleteProfile(p.name)}
            >
              <Trash2 size={12} />
            </button>
          {/if}
        </div>
      {/each}

      {#if profiles.length === 0}
        <p class="text-base-content/40 text-xs text-center py-4">No profiles yet.</p>
      {/if}
    </div>

    <div class="flex-1 min-w-0 pt-4 md:pt-0">
      {#if configReadonly}
        <div class="alert alert-warning mb-4 py-2 px-3 text-sm gap-2">
          <Lock size={14} class="shrink-0" />
          Config is managed externally and is read-only.
        </div>
      {/if}
      {#if !selectedProfile}
        <p class="text-base-content/40 text-sm text-center py-8">Select a profile to view it.</p>
      {:else if profileLoading}
        <div class="flex justify-center py-12">
          <span class="loading loading-spinner loading-md"></span>
        </div>
      {:else if profileDetail}
        <div class="flex flex-col gap-4">

          <div class="flex items-center gap-3 flex-wrap">
            <h2 class="font-bold text-lg flex items-center gap-2">
              {#if isReadonly}<Lock size={14} class="text-base-content/40" />{/if}
              {selectedProfile}
            </h2>
            {#if isReadonly}
              <Badge text="read-only" size="sm" />
            {/if}
            {#if profileDetail.active_tools?.length > 0}
              <span class="text-xs text-base-content/50">
                {profileDetail.active_tools.length} active tool{profileDetail.active_tools.length !== 1 ? "s" : ""}
              </span>
            {/if}
          </div>

          {#if isReadonly}
            {#if profileDetail.notes}
              <p class="text-sm text-base-content/60 italic">{profileDetail.notes}</p>
            {/if}
          {:else}
            <div class="flex flex-col gap-1">
              <span class="text-xs uppercase tracking-widest text-base-content/50">Notes</span>
              <textarea
                class="textarea textarea-bordered text-sm resize-none"
                placeholder="Add a description for this profile..."
                rows="2"
                bind:value={notesEdit}
              ></textarea>
            </div>
          {/if}

          <div class="card bg-base-200 shadow">
            <div class="card-body gap-4 p-4">
              <div class="flex items-center justify-between">
                <h3 class="text-xs uppercase tracking-widest text-base-content/50">Rules</h3>
                {#if !isReadonly && rulesMsg}
                  <span class="text-xs {rulesMsg.ok ? 'text-success' : 'text-error'}">{rulesMsg.text}</span>
                {/if}
              </div>

              <div class="flex flex-col gap-2">
                <span class="text-sm font-semibold">
                  Enabled
                  <InfoTip tooltip="Tools in the enabled list will be allowed for this profile. If the enabled list is empty, all tools will be enabled." />
                </span>
                <div class="flex flex-wrap gap-1 items-center min-h-8">
                  {#if isReadonly}
                    {#each (profileDetail.enabled ?? []) as toolName}
                      <span class="badge badge-outline gap-1">{toolName}</span>
                    {/each}
                    {#if (profileDetail.enabled ?? []).length === 0}
                      <span class="text-xs text-base-content/40">All tools</span>
                    {/if}
                  {:else}
                    {#each enabledEdit as toolName}
                      <span class="badge badge-outline gap-1">
                        {toolName}
                        <button onclick={() => (enabledEdit = enabledEdit.filter((x) => x !== toolName))}>
                          <X size={10} />
                        </button>
                      </span>
                    {/each}
                    <Select
                      options={allToolNames.filter((n) => !enabledEdit.includes(n))}
                      placeholder="add tool"
                      size="xs"
                      onselect={(val) => (enabledEdit = [...enabledEdit, val])}
                    />
                  {/if}
                </div>
              </div>

              <div class="flex flex-col gap-2">
                <span class="text-sm font-semibold">
                  Disabled
                  <InfoTip tooltip="Tools in the disabled list will be blocked for this profile. Applied after enabled rules, so if a tool is in both lists, it will be disabled." />
                </span>
                <div class="flex flex-wrap gap-1 items-center min-h-8">
                  {#if isReadonly}
                    {#each (profileDetail.disabled ?? []) as toolName}
                      <span class="badge badge-error gap-1">{toolName}</span>
                    {/each}
                    {#if (profileDetail.disabled ?? []).length === 0}
                      <span class="text-xs text-base-content/40">None</span>
                    {/if}
                  {:else}
                    {#each disabledEdit as toolName}
                      <span class="badge badge-error gap-1">
                        {toolName}
                        <button onclick={() => (disabledEdit = disabledEdit.filter((x) => x !== toolName))}>
                          <X size={10} />
                        </button>
                      </span>
                    {/each}
                    <Select
                      options={allToolNames.filter((n) => !disabledEdit.includes(n))}
                      placeholder="add tool"
                      size="xs"
                      onselect={(val) => (disabledEdit = [...disabledEdit, val])}
                    />
                  {/if}
                </div>
              </div>

              {#if !isReadonly}
                <button
                  class="btn btn-primary btn-sm gap-1 self-start"
                  onclick={saveRules}
                  disabled={rulesSaving}
                >
                  {#if rulesSaving}
                    <span class="loading loading-spinner loading-xs"></span>
                  {:else}
                    <Save size={14} />
                  {/if}
                  Save
                </button>
              {/if}
            </div>
          </div>

          {#if !isReadonly}
            <div class="card bg-base-200 shadow">
              <div class="card-body gap-4 p-4">
                <div class="flex items-center justify-between gap-2">
                  <h3 class="text-xs uppercase tracking-widest text-base-content/50">Tool overrides</h3>
                  {#if availableForOverride.length > 0}
                    <Select
                      options={availableForOverride.map((t) => t.name)}
                      placeholder="add override"
                      size="xs"
                      onselect={(val) => addOverrideFor(val)}
                    />
                  {/if}
                </div>

                {#if overrideToolNames.length === 0}
                  <p class="text-sm text-base-content/40">No overrides configured.</p>
                {:else}
                  <div class="flex flex-col gap-3">
                    {#each overrideToolNames as toolName}
                      {@const tool = tools.find((t) => t.name === toolName)}
                      <div class="border border-base-300 rounded-box p-3 flex flex-col gap-3">
                        <div class="flex items-center justify-between gap-2">
                          <span class="font-semibold text-sm">{toolName}</span>
                          <div class="flex items-center gap-2">
                            {#if overrideMsg[toolName]}
                              <span class="text-xs {overrideMsg[toolName].ok ? 'text-success' : 'text-error'}">
                                {overrideMsg[toolName].text}
                              </span>
                            {/if}
                            <button
                              class="btn btn-ghost btn-xs text-error"
                              onclick={() => deleteOverride(toolName)}
                            >
                              <Trash2 size={12} />
                            </button>
                          </div>
                        </div>

                        {#if tool?.config_fields?.length && overrideEdits[toolName]}
                          <div class="grid grid-cols-1 sm:grid-cols-2 gap-x-6 gap-y-3">
                            {#each tool.config_fields as field}
                              <div class="flex flex-col gap-1">
                                <div class="flex items-center gap-2">
                                  <span class="font-mono text-xs font-semibold">{field.name}</span>
                                  <span class="badge badge-ghost badge-xs">{field.type}</span>
                                  {#if field.required}
                                    <span class="badge badge-error badge-xs">required</span>
                                  {/if}
                                </div>
                                {#if field.type === "bool"}
                                  <label class="flex items-center gap-2 cursor-pointer mt-1">
                                    <input
                                      type="checkbox"
                                      class="toggle toggle-sm toggle-primary"
                                      bind:checked={overrideEdits[toolName][field.name]}
                                    />
                                    <span class="text-xs text-base-content/50">
                                      {overrideEdits[toolName][field.name] ? "enabled" : "disabled"}
                                    </span>
                                  </label>
                                {:else if field.type === "int"}
                                  <input
                                    type="number"
                                    step="1"
                                    class="input input-bordered input-sm font-mono"
                                    bind:value={overrideEdits[toolName][field.name]}
                                  />
                                {:else if field.type === "float"}
                                  <input
                                    type="number"
                                    step="any"
                                    class="input input-bordered input-sm font-mono"
                                    bind:value={overrideEdits[toolName][field.name]}
                                  />
                                {:else if field.type === "enum"}
                                  <select
                                    class="select select-bordered select-sm font-mono"
                                    bind:value={overrideEdits[toolName][field.name]}
                                  >
                                    {#each field.options as opt}
                                      <option value={opt}>{opt}</option>
                                    {/each}
                                  </select>
                                {:else}
                                  <input
                                    type="text"
                                    class="input input-bordered input-sm font-mono"
                                    bind:value={overrideEdits[toolName][field.name]}
                                  />
                                {/if}
                              </div>
                            {/each}
                          </div>
                          <button
                            class="btn btn-primary btn-sm gap-1 self-start"
                            onclick={() => saveOverride(toolName)}
                            disabled={overrideSaving[toolName]}
                          >
                            {#if overrideSaving[toolName]}
                              <span class="loading loading-spinner loading-xs"></span>
                            {:else}
                              <Save size={14} />
                            {/if}
                            Save
                          </button>
                        {:else}
                          <p class="text-xs text-base-content/40">This tool has no configurable fields.</p>
                        {/if}
                      </div>
                    {/each}
                  </div>
                {/if}
              </div>
            </div>
          {/if}

        </div>
      {/if}
    </div>
  </div>
{/if}
