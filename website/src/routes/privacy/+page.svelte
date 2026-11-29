<svelte:head>
  <title>Pluris Haven Privacy</title>
  <meta
    name="description"
    content="What Pluris Haven stores, what leaves your device, and how to contact us about privacy."
  />
</svelte:head>

<main id="main-content" tabindex="-1">
  <a class="back" href="/">Back to Pluris Haven</a>
  <section>
    <p class="eyebrow">Privacy</p>
    <h1>Privacy</h1>
    <p>
      Pluris Haven is operated by EndofTimeWorks LLC, doing business as EndofTimeWorks. You do not
      need an account to use the app locally. This pre-alpha has no public hosted account, online
      backup or device sync service. The app shows no ads and does not profile people.
    </p>
    <p>
      Privacy questions and requests: <a href="mailto:privacy@plurishaven.app"
        >privacy@plurishaven.app</a
      >. Security problems go to security@plurishaven.app.
    </p>
  </section>

  <section>
    <h2>Health-adjacent data</h2>
    <p>
      Plural system tools often hold notes about identity, safety, symptoms, relationships, and
      daily life. Pluris Haven is for personal tracking and journaling. It is not medical care,
      medical advice, crisis support, or a replacement for professional help.
    </p>
  </section>

  <section>
    <h2>What local encryption does and does not hide</h2>
    <p>
      Private text is encrypted with a key held in the device secure store. The current local
      database still needs unencrypted structure to work, including timestamps, row counts,
      relationship links, and status flags. Someone who obtains the raw database could infer
      activity patterns even without reading encrypted names or journal text.
    </p>
    <p>
      Keep device encryption and a screen lock enabled. Android cloud and device-transfer backups
      are disabled for app data. Export an encrypted archive if you need a copy you can restore on
      another device. On Android, reminder text is shown in unlocked notifications and may be kept
      by the system for scheduled reminders.
    </p>
  </section>

  <section>
    <h2>Online services</h2>
    <p>
      Local encrypted archives do not need an account or a server: you can export and restore one
      without either.
    </p>
    <p>
      The app also contains an optional server connection, off unless someone runs a server and
      turns registration on. A server like that stores your email address, display name, a hashed
      password, the names of signed-in devices, a short log of sign-ins and password changes, and
      friend requests. Backups are encrypted on your device before upload, so the server holds only
      data it cannot read. The server uses your IP address to limit repeated sign-in attempts and
      keeps it for that purpose only as a keyed hash that expires with the limit window. Server logs
      may still record IP addresses unless the operator turns that off. Password reset emails go
      through the mail provider the server's operator chooses.
    </p>
    <p>
      Crash reports are off in the builds published on this site. If a build turns them on, it sends
      technical error details to Sentry. It is set up to leave out screenshots, screen history and
      account details, but error text can occasionally include data the app was handling, so we
      cannot promise a report never contains names, journal text or identifiers.
    </p>
    <p>
      Importing from PluralKit contacts the PluralKit service with your token. Importing Simply
      Plural avatars can contact Simply Plural's avatar server. An import file can also contain
      remote avatar URLs; downloading them contacts the hosts named in that file. Choosing a remote
      avatar contacts its URL. Those operators have their own privacy practices.
    </p>
  </section>

  <section>
    <h2>Deletion and export</h2>
    <p>
      You can export local data from the app. Local data and copies you have exported remain under
      your control. There is no public hosted account to delete in this pre-alpha. On a server that
      offers accounts, deleting your account starts a 30-day grace period. After that, the server's
      scheduled cleanup removes the account and its stored backups. Servers run under the Pluris
      Haven licence must finish this within 31 days of your request, but we cannot check every
      server, and an operator's own database backups may keep copies until they expire.
    </p>
    <div class="actions">
      <a class="button" href="/terms">Read terms draft</a>
      <a class="button" href="/account-deletion">Account deletion status</a>
      <a class="button" href="/support">Report a concern</a>
    </div>
  </section>
</main>

<style>
  @import '../page.css';
</style>
