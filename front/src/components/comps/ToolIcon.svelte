<script lang="ts">
  const { iconName = "", size=16 }: { iconName: string , size: number} = $props();

  const genericFallbackUrl = "/Wrench.svg";
</script>

{#if iconName}
  <img
    src="https://cdn.simpleicons.org/{iconName}"
    alt={iconName + " icon"}
    class="opacity-50"
    width={size}
    height={size}
    style="filter: brightness(0) invert(1);"
    onerror={(e) => {
      const target = e.currentTarget as HTMLImageElement;
      target.src = genericFallbackUrl;
    }}
  />
{:else}
  <img
    src={genericFallbackUrl}
    alt={"Tool icon"}
    class="opacity-50"
    width={size}
    height={size}
    style="filter: brightness(0) invert(1);"
  />
{/if}
