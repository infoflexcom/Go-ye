# Video masters

The scripts and storyboards are in [`../VIDEO_SCRIPTS.md`](../VIDEO_SCRIPTS.md). This
folder holds what gets recorded from them.

**The masters are not committed.** Five 1080p videos are tens of megabytes each, and a
repository is not a video host. When a video is recorded:

1. Upload it to the hosting the app links to from **Help & Support**.
2. Record its SHA-256 here, so a file on somebody's laptop can be proved to be the one
   that was approved:

```
<sha256>  01-add-convert-1080x1920.en.mp4
<sha256>  02-followup-1080x1920.en.mp4
<sha256>  03-offline-1080x1920.en.mp4
<sha256>  04-dashboard-1920x1080.en.mp4
<sha256>  05-members-1920x1080.en.mp4
```

**The captions are committed**, as `*.en.srt`. They are small, they are the version a
translator works from, and they are what a viewer with the sound off reads.

## `i18n/`

One text file per video per language: `01-add-convert.yo.txt`, `.ha.`, `.ig.`, `.fr.`,
`.pcm.` — Yoruba, Hausa, Igbo, French, Pidgin. Each is the narration as it will be
spoken, not a word-for-word conversion of the English; a translator who has never seen
the screen is the wrong translator for "Promote to member".

Five videos × five languages is twenty-five files. They are recorded, not synthesised:
a machine voice mispronounces every Nigerian name, and a name read wrong is a person
the viewer does not trust.
