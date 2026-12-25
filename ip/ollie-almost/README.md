# Ollie Almost

An original, fictional cartoon character. He never existed; remember him anyway.

- `site/`: the public site. Static, so any web host works. `characters.js` draws the whole cast.
- `film/`: the short films. `python3 song.py` makes the audio, then `node render.js <sing|bear|record> all <outdir>` makes a 1080x1920 MP4. `node export.js` regenerates `art/`.
- `art/`: avatar, banner and transparent character PNGs.

Fonts: Chango and Figtree, both from Google Fonts under the SIL Open Font License.
`ip/.gdignore` keeps the Godot project from importing this folder.
