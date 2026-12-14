# TASK W2: cinematic full-screen hero for the website (user request 2026-12-13)

User showed a reference landing page (a big game's pre-register page) and asked for a site "like this". Take the
STRUCTURE and FEEL only; never copy its video, art, logo, text or code. Reference (described by Claude):
- full-bleed background video cycling close-ups of characters, dark overlay;
- one huge condensed uppercase headline centred (a date), one smaller line under it;
- one bright single CTA button centred, a round translucent play button next to the headline opens the trailer;
- a row of platform icons under the CTA; slim dark top bar: logo left, social icons + CTA right; nothing else in view.

## Build (website/index.html, local only)
- Replace the current hero with this layout. Headline: "WINTER FESTIVAL · DEC 15" style while the festival is upcoming /
  live (JS from the dates, falls back to "THE DRAGON LEGEND"), sub-line "FREE 3D ACTION RPG". One big Download button
  that detects the visitor's OS (Windows / macOS / Android / Linux, same 4 existing release URLs, fallback to the
  download section), round play button opens the existing trailer lightbox, platform icon row (simple inline SVGs drawn
  by you or from an open-licence icon set with its licence recorded; no brand logo misuse beyond plain OS names/marks
  commonly used on download pages). Slim top bar per the reference; keep existing nav sections reachable (menu).
- Background video: record NEW clips from our own game (Windows Godot GPU, see .agent-handoff/briefs/preface.md):
  cutscene close-ups (the scene_stage talk/clash shots), a power-up, a clash, Snowpeak festival. Use Godot's movie
  writer (`--write-movie C:/Users/Public/website/clips/x.avi --fixed-fps 30`) or frame shots + ffmpeg.exe (Windows
  path only). Edit to a 12-20 s loop, 1280x720, H.264 + WebM, no audio, target <= 2.5 MB total; poster image. Desktop
  only (screens < 700 px get the poster image), respect prefers-reduced-motion (poster only), preload=none until load.
- Keep everything below the hero (features, What's next, Winter Festival, FAQ, footer). Keep the audit wins (no third
  parties, a11y, contrast, focus, SEO tags, CLS 0, no trackers). Original text only, no franchise names; humanizer pass.
- Do NOT commit, push or publish.

## Verify
Playwright screenshots desktop 1440x900 + mobile 390x844 to C:/Users/Public/website/hero_*.png, page weight,
CLS, console errors, OS detection tested by overriding the user agent. Log in .agent-handoff/ and report.
