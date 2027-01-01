# Printing the book's drawings

`assets/three/` holds the pictures the app shows in its room and look pickers:
62 WebP files cut from the 3D book «بيوت المرشد» (`scene/`).

| file | what it is | size |
| --- | --- | --- |
| `<id>_house.webp` | a country's house, cut open | 420×420 |
| `<id>_m_person.webp` | its man, in the country's clothes | 336×560 |
| `<id>_f_person.webp` | its woman, in the country's clothes | 336×560 |
| `<id>_room.webp` | the room of its house | 760×548 |
| `guide_his_room.webp`, `guide_hers_room.webp` | the coach's own two rooms | 760×548 |

`<id>` is one of `egypt saudi syria morocco iraq yemen palestine sudan tunisia japan korea turkey italy india mexico`.

The pictures are painted by the book's own engine, not redrawn: `scene/src/print.ts`
drives the same scene the visitors see (the houses, the people, the rooms) and
reads the canvas back. It is only loaded when the page has `?print` in its URL.

## Re-printing them

```sh
cd scene
npm install
npm run build          # writes dist/index.html with the printer inside
cd tools
npm install
node render.mjs ../render-out          # or an id regex as the 2nd argument
# then, with ImageMagick:
for f in ../render-out/*.png; do
  convert -strip -quality 82 -define webp:alpha-quality=90 "$f" "../../assets/three/$(basename "${f%.png}").webp"
done
```

The render takes about twenty minutes: the scene is painted in software
(SwiftShader), and each drawing waits for its frames. Already-written files
are skipped, so an interrupted run can simply be started again.

`render.mjs` uses `@sparticuz/chromium`'s bundled Chromium by default; set
`CHROME_PATH` to use a Chrome you already have. On the serverless image the
extracted libraries have to be on `LD_LIBRARY_PATH` — the script points at
`/tmp/al2023/lib:/tmp`, which is where the `al2023.tar.br` in
`node_modules/@sparticuz/chromium/bin/` unpacks.
