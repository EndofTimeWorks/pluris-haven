<script lang="ts">
  import { mobileRelease } from '#lib/release.js';
  import lightLogo from '#lib/assets/favicon.svg';
</script>

<svelte:head>
  <title>Pluris Haven</title>
  <meta
    name="description"
    content="Pluris Haven is a pre-alpha, offline-first app for systems, collectives, individuals, and anyone who finds its tools useful."
  />
</svelte:head>

<header class="site-head">
  <a class="brand" href="/" aria-current="page">Pluris Haven</a>
  <nav aria-label="Main navigation">
    <a href="/download">Download</a>
    <a href="/docs">Import help</a>
    <a href="/changelog">Changelog</a>
    <a href="/support">Support</a>
    <a href="/privacy">Privacy</a>
  </nav>
</header>

<main id="main-content" tabindex="-1">
  <section class="intro" aria-labelledby="intro-heading">
    <div class="brand-art" aria-hidden="true">
      <img
        class="dark-logo"
        src="/brand/pluris-haven-alternate-dark.png"
        width="1200"
        height="1600"
        alt=""
      />
      <img class="light-logo" src={lightLogo} width="96" height="96" alt="" />
    </div>
    <p class="release-state">Android pre-alpha · {mobileRelease.version}</p>
    <h1 id="intro-heading">Pluris Haven</h1>
    <p class="lede">
      Keep track of members and fronts, and write notes and journals on your phone. Local use does
      not need an account.
    </p>
    <div class="actions">
      <a class="button primary" href={mobileRelease.universalApk.url}>
        Download Android APK <span>{mobileRelease.universalApk.size}</span>
      </a>
      <a class="button" href="/download">Installation and checksums</a>
    </div>
    <p class="caution">
      This is unfinished software. Expect bugs and keep an encrypted export of important data.
    </p>
  </section>

  <section aria-labelledby="privacy-heading">
    <h2 id="privacy-heading">Local data and backups</h2>
    <p>
      You can import data from supported apps and export a password-protected .phx.json backup. Your
      local records work without an account or a connection.
    </p>
    <p><a href="/privacy">How local data is stored</a></p>
  </section>

  <section aria-labelledby="accessibility-heading">
    <h2 id="accessibility-heading">Accessibility</h2>
    <p>
      You can adjust text size, contrast and motion. Screen-reader and physical-device testing is
      still in progress.
    </p>
  </section>
</main>

<footer>
  <span>plurishaven.app</span>
  <nav aria-label="Footer navigation">
    <a href="https://github.com/EndofTimeWorks/pluris-haven">Source</a>
    <a href="https://github.com/EndofTimeWorks/pluris-haven/issues">Issues</a>
    <a href="/download">Downloads</a>
    <a href="/terms">Terms</a>
  </nav>
</footer>

<style>
  :global(*) {
    box-sizing: border-box;
  }

  :global(body) {
    margin: 0;
    background: var(--page-bg);
    color: var(--text);
    font-family:
      ui-sans-serif,
      system-ui,
      -apple-system,
      BlinkMacSystemFont,
      'Segoe UI',
      sans-serif;
    text-size-adjust: 100%;
  }

  :global(a) {
    color: var(--link);
    text-underline-offset: 0.18em;
  }

  .site-head,
  main,
  footer {
    width: min(100% - 36px, 980px);
    margin-inline: auto;
  }

  .site-head,
  footer {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 24px;
    padding-block: 22px;
  }

  .site-head {
    border-bottom: 1px solid var(--border);
  }

  .brand {
    color: var(--text);
    font-size: 1.05rem;
    font-weight: 750;
    text-decoration: none;
  }

  nav {
    display: flex;
    flex-wrap: wrap;
    gap: 10px 18px;
  }

  nav a {
    color: var(--body-text);
  }

  main {
    min-height: 70vh;
  }

  section {
    max-width: 760px;
    padding-block: 42px;
  }

  section + section {
    border-top: 1px solid var(--border);
  }

  .intro {
    padding-block: clamp(48px, 7vw, 72px) 48px;
  }

  .brand-art {
    float: right;
    width: clamp(104px, 22vw, 168px);
    margin: 0 0 16px 24px;
  }

  .brand-art img {
    display: block;
    width: 100%;
    height: auto;
  }

  .brand-art .light-logo {
    display: none;
  }

  :global(html[data-theme='light']) .brand-art .dark-logo {
    display: none;
  }

  :global(html[data-theme='light']) .brand-art .light-logo {
    display: block;
  }

  @media (prefers-color-scheme: light) {
    :global(html:not([data-theme='dark'])) .brand-art .dark-logo {
      display: none;
    }

    :global(html:not([data-theme='dark'])) .brand-art .light-logo {
      display: block;
    }
  }

  .release-state,
  .caution {
    color: var(--muted-text);
    font-size: 0.92rem;
  }

  h1,
  h2,
  p {
    margin-top: 0;
  }

  h1 {
    max-width: none;
    margin-bottom: 20px;
    font-size: clamp(2.5rem, 6vw, 3.6rem);
    line-height: 1.05;
    letter-spacing: -0.025em;
  }

  h2 {
    margin-bottom: 14px;
    font-size: 1.35rem;
  }

  p {
    color: var(--body-text);
    line-height: 1.65;
  }

  .lede {
    max-width: 62ch;
    font-size: 1.1rem;
  }

  .actions {
    display: flex;
    flex-wrap: wrap;
    gap: 12px;
    margin-block: 28px 18px;
  }

  .button {
    display: inline-flex;
    min-height: 48px;
    align-items: center;
    justify-content: center;
    border: 1px solid var(--button-border);
    border-radius: 6px;
    padding: 0 16px;
    color: var(--text);
    font-weight: 700;
    text-decoration: none;
  }

  .button.primary {
    border-color: var(--primary-border);
    background: var(--primary-bg);
    color: var(--primary-text);
  }

  .button:hover,
  .button:focus-visible {
    border-color: var(--button-hover-border);
  }

  .button span {
    margin-left: 8px;
    color: var(--button-subtext);
    font-size: 0.86rem;
  }

  footer {
    border-top: 1px solid var(--border);
    color: var(--muted-text);
    font-size: 0.9rem;
  }

  @media (max-width: 680px) {
    .site-head,
    footer {
      align-items: flex-start;
      flex-direction: column;
    }

    .button {
      width: 100%;
    }
  }

  @media (forced-colors: active) {
    .button {
      border: 1px solid ButtonText;
    }
  }
</style>
