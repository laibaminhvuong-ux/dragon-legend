# TASK W: website audit + update (user request 2026-12-13)

Site source: /home/laptop_usd/dragon-ball/website/ (index.html, download/, media/). Published later by Claude with
tools/publish_site.sh to thedragonlegend.github.io/game-for-free; **you must NOT publish, push or run publish_site.sh**.
Read AGENT_HANDOFF.md, .agent-handoff/briefs/preface.md, and the website section of COLLABORATION.md (~line 1117) first.

## Skills to use (read their SKILL.md in ~/.claude/skills/)
web-quality-audit (+ seo, performance, core-web-vitals, accessibility, best-practices), landing-page,
build-awwwards-quality-sites / animation-on-scroll / gsap-scrolltrigger-storytelling (only if they fit a light page),
example-skills:frontend-design, humanizer (all copy), playwright-cli (~/bin/playwright-cli) for screenshots.
Note: web-quality-audit's scripts/analyze.sh needs `jq`, which is not installed; do the checks by hand or with node.

## 1. Audit first
Run an evidence-led audit of the current page (desktop + mobile 390 px): performance (image weights in media/, lazy
loading, LCP image, fonts, CLS), accessibility (contrast, alt text, headings, focus, keyboard, reduced motion), SEO
(title, description, Open Graph/Twitter card, canonical, structured data VideoGame/SoftwareApplication, sitemap.xml,
robots.txt), best practices. Write the findings to .agent-handoff/reports/2026-12-13-website-audit.md (plain English).

## 2. Fix and update
- Fix the audit findings (convert heavy images to WebP/AVIF with fallbacks if a converter is available; ffmpeg.exe at
  the Windows winget path writes only Windows paths, see preface; keep originals).
- Content: the download is still the released version (check index.html / download links for the current version);
  the new work is NOT released yet. Add a clear "Coming in the next update" section (not claiming it's in the current
  download): Adventurers' Guild + Event Map; Rift Patrol as one continuous story "The Unwound Hours" with Continue story;
  66 skippable cinematic story scenes (talk, power-up, clash, hand-off into the fight); Instant Transfer on I after the
  Yardrat quest; Events panel on the title screen; Winter Festival Dec 15 - Jan 6 (outfits, Rime King). Use the
  screenshots in C:/Users/Public/{guild,rift,cutscenes,transfer,xmas*}/ (look, pick the best, compress into website/media/).
- Improve the landing structure per the landing-page skill (strong hero with the download button, features, events,
  screenshots, FAQ, footer), keep the site light (no frameworks/CDNs unless already used; no trackers/analytics/cookies:
  the project never collects player data), keep the existing look's identity, original text only, no franchise names
  (game names table: the in-game renamed names are fine; never canon names or logos).
- Keep every existing link/download URL working; keep docs/ redirects untouched.

## 3. Verify
Screenshots (desktop + mobile, before/after) to C:/Users/Public/website/. Re-run the audit checks and list before/after.
Log to .agent-handoff/ (work-log, validation, snapshot). Report: findings, what changed, screenshots, anything not done.
Do not commit, push or publish.
