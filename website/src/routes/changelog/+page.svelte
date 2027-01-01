<script lang="ts">
  import { mobileRelease } from '#lib/release.js';
</script>

<svelte:head>
  <title>Pluris Haven Changelog</title>
  <meta name="description" content="Pluris Haven mobile release notes." />
</svelte:head>

<main id="main-content" tabindex="-1">
  <a class="back" href="/">Back to Pluris Haven</a>
  <section>
    <h1>Release notes</h1>
    <p>Pluris Haven is still in pre-alpha. Keep a backup of data you care about.</p>
    <div class="actions">
      <a class="button primary" href={mobileRelease.releaseUrl}>
        Read notes for {mobileRelease.version}
      </a>
      <a
        class="button"
        href="https://github.com/EndofTimeWorks/pluris-haven/blob/main/CHANGELOG.md"
      >
        Full changelog
      </a>
    </div>
  </section>
</main>

<style>
  @import '../page.css';
</style>
