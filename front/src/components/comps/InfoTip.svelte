<script lang="ts">
  import { CircleQuestionMark } from "@lucide/svelte";

  let {
    tooltip,
  }: {
    tooltip: string;
  } = $props();
</script>

<div class="tooltip" data-tip={tooltip}>
  <CircleQuestionMark class="size-3 text-base-content/40 align-middle"/>
</div>
