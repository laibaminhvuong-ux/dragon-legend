# Website audit: before and after (2026-12-13, TASK W)

Page: website/index.html (published later to https://thedragonlegend.github.io/game-for-free/). Checked locally with
playwright-cli at 1440x900 and 390x844 (Chromium; numbers are from a local server with no cache, measured 2.5 s after load).
Not published, not committed.

## Numbers

| Check | Before | After |
|---|---|---|
| Bytes loaded, desktop | 4,899 KB, 15 requests | 3,740 KB, 15 requests |
| Bytes loaded, mobile 390 px | 4,281 KB, 14 requests | ~2,230 KB, 12-13 requests |
| Third-party origins | 2 (fonts.googleapis.com, fonts.gstatic.com) | 0 |
| LCP element / time | H1 text, 236 ms desktop, 188 ms mobile | H1 text, 268-352 ms desktop, 176-184 ms mobile (local, noise) |
| CLS | 0 / 0 | 0 / 0 (a 0.042 mobile shift from the font swap was fixed by preloading Inter) |
| Images without width/height | 24 | 1 (the empty lightbox image) |
| Images without alt | 0 | 0 |
| Title | "The Dragon Legend" | "The Dragon Legend: free 3D action RPG for PC, Mac, Android and Linux" |
| Canonical / og:url / og:type / Twitter card | none | all present |
| og:image | relative `media/powerup.webp` (most crawlers ignore relative URLs) | absolute 1200x630 `media/og-image.jpg` with alt |
| Structured data | none | JSON-LD VideoGame (free offer, platforms, 1-8 players, version 0.0.8) |
| sitemap.xml | none | added (home + download page) |
| Skip link | no | yes |
| Console errors | 0 | 0 |
| Duplicate ids / broken in-page anchors | - | 0 / 0 |

## Findings and what was done

### Performance
- **The nav logo and favicon were the 512 px icon.png (266 KB), loaded twice.** Now a 64 px icon-64.png (9 KB); icon.png kept as the 512 px icon and for the download page.
- **Cards and the gallery loaded 1920 px images (600+ KB each) into 300-400 px boxes.** Every screenshot now has an 800 px WebP (9-61 KB) via srcset/sizes; the full file stays as `src`, so the lightbox still opens the full image. Originals untouched.
- **All five hero slides downloaded at once.** Only the first (the LCP background) loads up front, preloaded with high priority; the other four load after the `load` event.
- **The hero video (1.4 MB) loaded on phones too, with preload="auto".** It now uses preload="none" and only plays on screens 700 px and wider; phones keep the slideshow. Reduced motion and data saver still skip it.
- **Google Fonts was render-blocking and a third-party request.** Anton and Inter (latin, OFL) are now served from website/fonts/ (67 KB total, both preloaded, licences included).
- The trailer player's duplicate poster was removed (it only shows after clicking play).
- Not done: the hero slides are still 1920 px on phones (an 800 px slide looked soft when scaled to cover a tall screen); trailer videos are 10-11 MB but load only on demand (preload none).

### Accessibility
- **White text on the orange buttons was 3.1:1** (fails AA for 14 px text). Primary buttons and the "Your device" tag now use #d63c0a (4.66:1). The orange stays for headings and borders.
- **Footer and file-name grey #6f7888 was 4.25:1 / 3.5:1.** Now #8b94a5 (6.2:1 / 5.1:1).
- **No visible keyboard focus on the slanted buttons** (clip-path cut off the outline). Added :focus-visible outlines inside the shape, plus outlines for links, summaries and buttons.
- **Menu button had no state.** Now aria-expanded/aria-controls, kept in sync; the inline onclick handler is gone.
- **Lightbox and trailer player** did not move focus. They now focus their Close button, return focus on close (Escape or click), and are marked as modal dialogs; the lightbox image gets the screenshot's alt text.
- **Content was invisible without JavaScript** (`.reveal` started at opacity 0). Now it is only hidden when JS has run (`html.js`).
- **Reduced motion** only stopped the Ken Burns zoom. It now also stops the slideshow rotation, smooth scrolling, reveal and hover movement.
- Added a skip link and a `<main>` landmark.
- Not done: the trailer has no captions (it has no dialogue).

### SEO
- Title, canonical, og:type/url/site_name, absolute og:image with size and alt, Twitter large card, JSON-LD VideoGame and sitemap.xml added. The download page got a canonical and an absolute og:image.
- robots.txt was not added: this is a project page, and crawlers only read robots.txt at the domain root (thedragonlegend.github.io/robots.txt), which this repo does not serve. Nothing on the site needs blocking anyway.

### Best practices / project rules
- **Canon names in the copy** (checked against godot/data/names.json): Frieza, Kame House, Capsule Corp, Beerus, Ultra Instinct, Namekian(s), Frost Demon(s), Majin, Saiyans, and "Dragon Ball" in the footer. All replaced with the in-game names (Frigor, Kama House, Kapsule Corp, Beeros, Ultra Intuition, Nameckian, Frost Fiend, Majinn, Saiyars). The footer now reads "A free, unofficial fan-made game. Not affiliated with or endorsed by any company or rights holder. No ads, no tracking, no cookies." The only remaining hit is "Android" (the phone OS).
- No trackers, analytics or cookies, and now no third-party requests either. Download links are unchanged (GitHub releases/latest/download/<file>), and docs/ redirects were not touched.
- No CSP: GitHub Pages can't send headers, and a meta CSP would need 'unsafe-inline' for the inline script/styles, so it would add little.

## Content
- The released version is still 0.0.8 (godot/core/version.gd, hero, JSON-LD). Nothing claims the new work is in the download.
- New "What's next" section (nav: Next update; a hero line links to it): Adventurers' Guild + Event Map, title-screen Events, Rift Patrol "The Unwound Hours" with Continue story, 66 skippable story scenes, Instant Transfer on I after the Yardran quest, and a Winter Festival card (Dec 15 - Jan 6, five winter outfits, the Rime King). Every card is labelled "Not released yet". Screenshots come from C:/Users/Public/{guild,rift,cutscenes,transfer,xmas09,xmas_final}, compressed to 1280 px + 800 px WebP (14-77 KB each).
- Two new FAQ entries: "When is the next update?" (no date) and "Does the game or this site collect my data?".
