/* epub2biblepack.js: turn a Bible EPUB into a .scripturepack, in a web browser or in Node.

   Knows one EPUB so far: the NET Bible 2.1 e-book, free to download from bible.org
   (https://bible.org/downloads, NETBIBLE21.epub). Its text and notes are © Biblical Studies Press:
   the pack is for your own use. Nothing is uploaded; the conversion runs where this file runs.

   Browser:  <script src="epub2biblepack.js"></script>
             const r = await Epub2Biblepack.convert(arrayBuffer);   // r.manifest, r.books, r.notes, r.report
             const bytes = await Epub2Biblepack.pack(r);              // the .scripturepack (a zip), Uint8Array
   Node 18+: node epub2biblepack.js NETBIBLE21.epub [-o bible-net-en.scripturepack] [--folder DIR]

   How the NET EPUB is laid out (one XHTML file per chapter, in the OPF spine):
     <title>NET Bible 2.1 Genesis 4</title>          book and chapter
     <p class="bodytext"> / "bodyblock"              prose paragraph (bodyblock: no new ¶)
     <p class="poetry"> / "otpoetry" / "poetrybreak"  one poetic line (poetrybreak starts a stanza)
     <p class="psasuper">                            a psalm's title
     <p class="paragraphtitle"> / "sosspeaker" / "lamhebrew"   headings, not kept (no place for them
                                                     in the format); a note on one moves to the next verse
     <span class="verse">4:1</span>                  verse number
     <sup><a id="n010041" href="file5_notes.xhtml#n010041">1</a></sup>   note marker
     <span class="smcaps">Lord</span>                small capitals
   Each chapter's notes are in fileN_notes.xhtml: <p id="n010041"><a>1</a> <p><b>tn</b> …</p><p><b>sn</b> …</p></p>
*/
(function (root) {
  "use strict";

  // ---------- ZIP: read (the EPUB) and write (the pack) ----------

  async function pipe(u8, stream) {
    return new Uint8Array(await new Response(new Blob([u8]).stream().pipeThrough(stream)).arrayBuffer());
  }

  function readZip(buf) {
    const u8 = buf instanceof Uint8Array ? buf : new Uint8Array(buf);
    const dv = new DataView(u8.buffer, u8.byteOffset, u8.byteLength);
    let e = -1;
    for (let i = u8.length - 22; i >= Math.max(0, u8.length - 65557); i--) if (dv.getUint32(i, true) === 0x06054b50) { e = i; break; }
    if (e < 0) throw new Error("This is not an EPUB (no zip directory found).");
    const entries = new Map(), dec = new TextDecoder("utf-8");
    let p = dv.getUint32(e + 16, true);
    for (let k = dv.getUint16(e + 10, true); k > 0; k--) {
      if (dv.getUint32(p, true) !== 0x02014b50) throw new Error("The EPUB's zip directory is damaged.");
      const nlen = dv.getUint16(p + 28, true), xlen = dv.getUint16(p + 30, true), clen = dv.getUint16(p + 32, true);
      entries.set(dec.decode(u8.subarray(p + 46, p + 46 + nlen)), {
        method: dv.getUint16(p + 10, true), csize: dv.getUint32(p + 20, true), at: dv.getUint32(p + 42, true) });
      p += 46 + nlen + xlen + clen;
    }
    async function bytes(name) {
      const en = entries.get(name);
      if (!en) throw new Error(`The EPUB has no ${name}.`);
      const start = en.at + 30 + dv.getUint16(en.at + 26, true) + dv.getUint16(en.at + 28, true);
      const raw = u8.subarray(start, start + en.csize);
      if (en.method === 0) return raw;
      if (en.method === 8) return pipe(raw, new DecompressionStream("deflate-raw"));
      throw new Error(`${name}: unsupported zip compression (${en.method}).`);
    }
    return { names: [...entries.keys()], has: (n) => entries.has(n), text: async (n) => dec.decode(await bytes(n)) };
  }

  const CRC = new Uint32Array(256).map((_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
  const crc32 = (u8) => { let c = 0xffffffff; for (const b of u8) c = CRC[(c ^ b) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };

  // files: [[name, string]] -> Uint8Array (deflated entries, UTF-8 names, dated 1980-01-01)
  async function writeZip(files) {
    const enc = new TextEncoder(), parts = [], dir = [];
    let off = 0;
    for (const [name, text] of files) {
      const nm = enc.encode(name), data = enc.encode(text), z = await pipe(data, new CompressionStream("deflate-raw"));
      const head = (size, sig) => { const h = new DataView(new ArrayBuffer(size)); h.setUint32(0, sig, true); return h; };
      const fill = (h, o) => {   // the fields local and central headers share, from offset o
        h.setUint16(o, 20, true); h.setUint16(o + 2, 0x0800, true); h.setUint16(o + 4, 8, true);
        h.setUint16(o + 6, 0, true); h.setUint16(o + 8, 0x21, true); h.setUint32(o + 10, crc32(data), true);
        h.setUint32(o + 14, z.length, true); h.setUint32(o + 18, data.length, true); h.setUint16(o + 22, nm.length, true);
      };
      const loc = head(30, 0x04034b50); fill(loc, 4);
      const cen = head(46, 0x02014b50); cen.setUint16(4, 20, true); fill(cen, 6); cen.setUint32(42, off, true);
      parts.push(new Uint8Array(loc.buffer), nm, z);
      dir.push(new Uint8Array(cen.buffer), nm);
      off += 30 + nm.length + z.length;
    }
    const dsize = dir.reduce((s, a) => s + a.length, 0), end = new DataView(new ArrayBuffer(22));
    end.setUint32(0, 0x06054b50, true); end.setUint16(8, files.length, true); end.setUint16(10, files.length, true);
    end.setUint32(12, dsize, true); end.setUint32(16, off, true);
    const all = [...parts, ...dir, new Uint8Array(end.buffer)], out = new Uint8Array(off + dsize + 22);
    let at = 0;
    for (const a of all) { out.set(a, at); at += a.length; }
    return out;
  }

  // ---------- XHTML: a small tokenizer (the EPUB is well-formed XML) ----------

  const ENT = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " " };
  const decode = (s) => s.replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (m, e) =>
    e[0] === "#" ? String.fromCodePoint(e[1] === "x" || e[1] === "X" ? parseInt(e.slice(2), 16) : +e.slice(1)) : ENT[e] ?? m);

  function* tokens(src) {
    const re = /<!--[\s\S]*?-->|<\?[\s\S]*?\?>|<!\[CDATA\[([\s\S]*?)\]\]>|<![^>]*>|<(\/?)([A-Za-z][\w:.-]*)((?:[^>"']|"[^"]*"|'[^']*')*?)(\/?)>|([^<]+)/g;
    let m;
    while ((m = re.exec(src))) {
      if (m[6] !== undefined) yield { t: "text", s: decode(m[6]) };
      else if (m[1] !== undefined) yield { t: "text", s: m[1] };
      else if (m[3]) {
        if (m[2]) { yield { t: "close", name: m[3] }; continue; }
        const attrs = {};
        for (const a of m[4].matchAll(/([\w:.-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g)) attrs[a[1]] = decode(a[2] ?? a[3]);
        yield { t: "open", name: m[3], attrs };
        if (m[5]) yield { t: "close", name: m[3] };
      }
    }
  }

  // ---------- inline markup (pack markup: {i|…} {sc|…} {n|id}, escapes \{ \} \\) ----------

  const BIDI = /[‎‏‪-‮⁦-⁩]/g;
  const escText = (s) => s.replace(BIDI, "").replace(/[\\{}]/g, (c) => "\\" + c);
  const SUP = { 0: "⁰", 1: "¹", 2: "²", 3: "³", 4: "⁴", 5: "⁵", 6: "⁶", 7: "⁷", 8: "⁸", 9: "⁹", "+": "⁺", "-": "⁻", "(": "⁽", ")": "⁾",
    a: "ᵃ", b: "ᵇ", c: "ᶜ", d: "ᵈ", e: "ᵉ", f: "ᶠ", g: "ᵍ", h: "ʰ", i: "ⁱ", j: "ʲ", k: "ᵏ", l: "ˡ", m: "ᵐ", n: "ⁿ", o: "ᵒ", p: "ᵖ", r: "ʳ", s: "ˢ", t: "ᵗ", u: "ᵘ", v: "ᵛ", w: "ʷ", x: "ˣ", y: "ʸ", z: "ᶻ" };
  const superscript = (s) => ([...s].every((c) => SUP[c]) ? [...s].map((c) => SUP[c]).join("") : s);
  // "Lord" -> L{sc|ORD}; "mss" -> {sc|MSS}: the format writes small capitals in upper case
  function smallCaps(s) {
    s = s.replace(BIDI, "");
    const lead = /^[^a-z]*/.exec(s)[0], rest = s.slice(lead.length);
    return escText(lead) + (rest ? `{sc|${escText(rest.toUpperCase())}}` : "");
  }

  /* Writes the inline content of one element stream into text, following the format's rules:
     italic spans never nest, small capitals may sit inside italic, nothing else nests. */
  class Inline {
    constructor() { this.out = ""; this.italic = 0; this.capture = null; }
    text(s) {
      if (this.capture) { this.capture.s += s; return; }
      if (/^(\{n\|[^}]*\})*$/.test(this.out)) s = s.trimStart();   // no space after a moved heading's marker
      this.out += escText(s);
    }
    raw(s) { this.out += s; }
    // italic straight after italic continues the same span: {i|of the rovers:}, not {i|of the rovers}{i|:}
    openItalic() {
      if (this.italic++ > 0) return;
      if (this.closedAt === this.out.length) this.out = this.out.slice(0, -1);
      else this.out += "{i|";
    }
    closeItalic() { if (this.italic > 0 && --this.italic === 0) { this.out += "}"; this.closedAt = this.out.length; } }
    startCapture(kind) { this.capture = { kind, s: "" }; }
    endCapture() {
      const c = this.capture; this.capture = null;
      if (!c) return;
      if (c.kind === "sc") this.out += smallCaps(c.s);
      else if (c.kind === "sup") this.out += escText(superscript(c.s));
    }
    // close italic left open at a block's end, and tidy spaces
    finish() {
      if (this.italic) { this.out += "}"; this.italic = 0; }
      const s = this.out.replace(/\s+/g, " ").replace(/\{i\|\s*\}/g, "").replace(/\{i\| /g, " {i|").replace(/ \}/g, "} ");
      this.out = "";
      this.closedAt = null;   // a position in the text just returned: the next block must not join onto it
      return s.replace(/\s+/g, " ").trim();
    }
  }

  // ---------- the NET Bible EPUB ----------

  const BOOKS = [  // [name in the EPUB's <title>, USFM code, name shown]
    ["Genesis", "GEN"], ["Exodus", "EXO"], ["Leviticus", "LEV"], ["Numbers", "NUM"], ["Deuteronomy", "DEU"],
    ["Joshua", "JOS"], ["Judges", "JDG"], ["Ruth", "RUT"], ["1 Samuel", "1SA"], ["2 Samuel", "2SA"],
    ["1 Kings", "1KI"], ["2 Kings", "2KI"], ["1 Chronicles", "1CH"], ["2 Chronicles", "2CH"], ["Ezra", "EZR"],
    ["Nehemiah", "NEH"], ["Esther", "EST"], ["Job", "JOB"], ["Psalms", "PSA"], ["Proverbs", "PRO"],
    ["Ecclesiastes", "ECC"], ["Song of Solomon", "SNG", "Song of Songs"], ["Isaiah", "ISA"], ["Jeremiah", "JER"],
    ["Lamentations", "LAM"], ["Ezekiel", "EZK"], ["Daniel", "DAN"], ["Hosea", "HOS"], ["Joel", "JOL"],
    ["Amos", "AMO"], ["Obadiah", "OBA"], ["Jonah", "JON"], ["Micah", "MIC"], ["Nahum", "NAM"], ["Habakkuk", "HAB"],
    ["Zephaniah", "ZEP"], ["Haggai", "HAG"], ["Zechariah", "ZEC"], ["Malachi", "MAL"], ["Matthew", "MAT"],
    ["Mark", "MRK"], ["Luke", "LUK"], ["John", "JHN"], ["Acts", "ACT"], ["Romans", "ROM"], ["1 Corinthians", "1CO"],
    ["2 Corinthians", "2CO"], ["Galatians", "GAL"], ["Ephesians", "EPH"], ["Philippians", "PHP"], ["Colossians", "COL"],
    ["1 Thessalonians", "1TH"], ["2 Thessalonians", "2TH"], ["1 Timothy", "1TI"], ["2 Timothy", "2TI"], ["Titus", "TIT"],
    ["Philemon", "PHM"], ["Hebrews", "HEB"], ["James", "JAS"], ["1 Peter", "1PE"], ["2 Peter", "2PE"], ["1 John", "1JN"],
    ["2 John", "2JN"], ["3 John", "3JN"], ["Jude", "JUD"], ["Revelation", "REV"]];
  const BOOK = new Map(BOOKS.map(([n, code, shown]) => [n, { code, name: shown || n }]));

  // Where the NET's verses are not the KJV's verses one for one. Psalm titles map to nothing.
  const KJV_FIXED = {
    "2CO.13.12": ["2CO.13.12", "2CO.13.13"], "2CO.13.13": ["2CO.13.14"],   // the KJV splits the greetings in two
    "PHP.1.16": ["PHP.1.17"], "PHP.1.17": ["PHP.1.16"],                    // the Greek order of vv. 16–17
    "3JN.1.15": ["3JN.1.14"],                                              // the KJV's 3 John 14 is two verses in the NET
    "REV.12.18": ["REV.13.1"],                                             // the NET ends chapter 12 with half of the KJV's 13:1
  };

  const LINE = new Set(["poetry", "otpoetry", "poetrybreak"]);
  const HEADING = new Set(["paragraphtitle", "sosspeaker", "lamhebrew"]);
  const SKIP = new Set(["head", "h1", "h2", "h3", "table", "title", "script", "style"]);

  const dirOf = (p) => p.slice(0, p.lastIndexOf("/") + 1);
  function resolve(base, href) {
    const out = [];
    for (const part of (dirOf(base) + href.split("#")[0]).split("/")) part === ".." ? out.pop() : part && part !== "." && out.push(part);
    return out.join("/");
  }

  async function readEpub(zip) {
    const container = await zip.text("META-INF/container.xml");
    const opfPath = /full-path\s*=\s*"([^"]+)"/.exec(container)?.[1];
    if (!opfPath) throw new Error("The EPUB has no package file (content.opf).");
    const opf = await zip.text(opfPath), items = new Map(), spine = [];
    let title = "";
    for (const tok of opf.matchAll(/<(item|itemref)\b([^>]*)>|<dc:title[^>]*>([^<]*)/g)) {
      if (tok[3] !== undefined) { title = title || decode(tok[3]).trim(); continue; }
      const a = Object.fromEntries([...tok[2].matchAll(/([\w:-]+)\s*=\s*"([^"]*)"/g)].map((x) => [x[1], decode(x[2])]));
      if (tok[1] === "item") items.set(a.id, resolve(opfPath, a.href));
      else if (items.has(a.idref)) spine.push(items.get(a.idref));
    }
    const rights = /<dc:rights[^>]*>([^<]*)/.exec(opf)?.[1];
    const language = (/<dc:language[^>]*>([^<]*)/.exec(opf)?.[1] || "").trim().toLowerCase();
    return { title, language, rights: rights ? decode(rights).trim() : "", spine };
  }

  // <span class=…>: transliterations in italic, small capitals; other spans (hebrew, greek, apparatus) as plain text
  function openSpan(w, cls) {
    if (cls === "translit") { w.openItalic(); return "i"; }
    if (cls === "smcaps") { w.startCapture("sc"); return "sc"; }
    return "";
  }
  function closeSpan(w, what) {
    if (what === "i") w.closeItalic();
    else if (what === "sc") w.endCapture();
  }

  // a chapter's notes file -> Map(source id -> note markup)
  function parseNotes(xhtml) {
    const notes = new Map();
    let depth = 0, id = null, paras = [], w = null, backlink = false, skip = 0, label = false, spans = [];
    for (const tk of tokens(xhtml)) {
      if (tk.t === "open") {
        if (SKIP.has(tk.name)) { skip++; continue; }
        if (skip) continue;
        if (tk.name === "p") {
          depth++;
          if (depth === 1 && tk.attrs.id) { id = tk.attrs.id; paras = []; w = new Inline(); spans = []; }
          else if (id) { const s = w.finish(); if (s) paras.push(s); }
        } else if (!id) continue;
        else if (tk.name === "a" && depth === 1 && !paras.length && !w.out.trim()) backlink = true;
        else if (tk.name === "b") label = true;
        else if (tk.name === "i") w.openItalic();
        else if (tk.name === "span") spans.push(openSpan(w, tk.attrs.class));
        else if (tk.name === "sup") w.startCapture("sup");
        else if (tk.name === "br") w.text(" ");
      } else if (tk.t === "close") {
        if (SKIP.has(tk.name)) { skip--; continue; }
        if (skip) continue;
        if (!id) { if (tk.name === "p") depth = Math.max(0, depth - 1); continue; }
        if (tk.name === "p") {
          const s = w.finish();
          if (s) paras.push(s);
          if (depth === 1) { notes.set(id, paras.join("\n")); id = null; }
          depth--;
        } else if (tk.name === "a") backlink = false;
        else if (tk.name === "b") label = false;
        else if (tk.name === "i") w.closeItalic();
        else if (tk.name === "span") closeSpan(w, spans.pop());
        else if (tk.name === "sup") w.endCapture();
      } else if (id && !skip && !backlink) {
        // the note's type label (tn, sn, tc, map) is bold; the format has no bold, so it is italic
        if (label && /^\s*(tn|sn|tc|map)\s*$/.test(tk.s)) w.raw(`{i|${tk.s.trim()}}`);
        else w.text(tk.s);
      }
    }
    return notes;
  }

  async function convertNet(zip, epub) {
    const report = { books: 0, chapters: 0, verses: 0, titles: 0, notes: 0, headingNotes: 0, warnings: [] };
    const warn = (s) => { if (report.warnings.length < 200) report.warnings.push(s); };
    const books = new Map(), notesOut = [], notesFiles = new Map();
    let nextNote = 0;

    for (const path of epub.spine) {
      const xhtml = await zip.text(path);
      const m = /<title>\s*NET Bible [\d.]+ (.+?) (\d+)\s*<\/title>/.exec(xhtml);
      if (!m) continue;                                       // cover, preface, a book's chapter list
      const info = BOOK.get(m[1]);
      if (!info) { warn(`${path}: unknown book “${m[1]}”, skipped`); continue; }
      if (!books.has(info.code)) { books.set(info.code, { ...info, records: [] }); report.books++; nextNote = 0; }
      const book = books.get(info.code);
      const chapter = +m[2], recs = book.records;
      report.chapters++;

      // the verse being written: a chapter's file may begin by finishing the last chapter's last verse
      let rec = recs[recs.length - 1] || null;
      let kind = null;         // class of the <p> being read
      let w = new Inline();    // writes the current block
      let blockOpen = false;   // a block for this <p> has been started in rec
      let fresh = false;       // no verse yet in this <p>
      let heading = null;      // {text, markers} of a heading being read
      let pending = "";        // markers from a heading, waiting for the next verse's text
      let verseSpan = null, sup = null, skip = 0, spans = [];
      const pendingNotes = [];

      const flush = () => {    // end the current block: its text goes to rec
        if (!w || !rec || !kind) return;
        const s = w.finish();
        if (s && blockOpen) rec.blocks[rec.blocks.length - 1].text += (rec.blocks[rec.blocks.length - 1].text ? " " : "") + s;
        else if (s) rec.blocks.push({ type: LINE.has(kind) ? "line" : "prose", indent: 0, text: s });
        blockOpen = !!s || blockOpen;
      };
      const startVerse = (c, v, role) => {
        flush();
        rec = { c, v, at: [], blocks: [] };
        if (role) rec.role = role;
        else if (fresh && (kind === "bodytext" || kind === "poetrybreak")) rec.para = true;
        recs.push(rec);
        w = new Inline(); blockOpen = false;
        if (pending) { w.raw(pending); pending = ""; }
      };
      const target = () => heading ? heading.w : w;

      for (const tk of tokens(xhtml)) {
        if (tk.t === "open") {
          const cls = tk.attrs.class || "";
          if (SKIP.has(tk.name)) { skip++; continue; }
          if (skip) continue;
          if (tk.name === "p") {
            kind = cls; fresh = true;
            if (HEADING.has(cls)) { heading = { w: new Inline(), markers: "" }; continue; }
            if (cls === "psasuper") { startVerse(chapter, 0, "title"); report.titles++; fresh = false; continue; }
          } else if (tk.name === "span" && cls === "verse") verseSpan = "";
          else if (tk.name === "sup") sup = { id: null, href: null };
          else if (tk.name === "a" && sup) { sup.id = tk.attrs.id; sup.href = tk.attrs.href; }
          else if (tk.name === "i") target()?.openItalic();
          else if (tk.name === "span") spans.push(target() ? openSpan(target(), cls) : "");
          else if (tk.name === "br") target()?.text(" ");
        } else if (tk.t === "close") {
          if (SKIP.has(tk.name)) { skip--; continue; }
          if (skip) continue;
          if (tk.name === "p") {
            if (heading) { heading.text = heading.w.finish(); pending += heading.markers; heading = null; }
            else if (rec) { flush(); w = new Inline(); blockOpen = false; }   // the paragraph's text, as its own kind of block
            kind = null;
          } else if (tk.name === "span" && verseSpan !== null) {
            const cv = /^(\d+):(\d+)$/.exec(verseSpan.trim());
            if (!cv) warn(`${book.code} ${chapter}: odd verse number “${verseSpan}”`);
            else {
              startVerse(+cv[1], +cv[2]); fresh = false; report.verses++;
            }
            verseSpan = null;
          } else if (tk.name === "sup" && sup) {
            if (sup.id) {
              const id = book.code + ++nextNote, file = resolve(path, sup.href || "");
              pendingNotes.push({ id, src: (sup.href || "").split("#")[1] || sup.id, file, heading });
              const mk = `{n|${id}}`;
              if (heading) heading.markers += mk;
              else if (!rec) { pending += mk; warn(`${book.code} ${chapter}: note before the first verse`); }
              else w.raw(mk);
              pendingNotes[pendingNotes.length - 1].rec = heading || !rec ? null : rec;
            } else target()?.text(superscript(sup.text || ""));
            sup = null;
          } else if (tk.name === "i") target()?.closeItalic();
          else if (tk.name === "span") { const what = spans.pop(); if (target()) closeSpan(target(), what); }
        } else if (!skip) {
          if (verseSpan !== null) verseSpan += tk.s;
          else if (sup) { if (!sup.id) sup.text = (sup.text || "") + tk.s; }
          else if (heading) heading.w.text(tk.s);
          else if (kind && rec) {
            if (pending && tk.s.trim()) { w.raw(pending); pending = ""; }   // a heading in the middle of a verse
            w.text(tk.s);
          }
          else if (kind && tk.s.trim()) warn(`${book.code} ${chapter}: text before the first verse: “${tk.s.trim().slice(0, 40)}”`);
        }
      }
      flush();
      if (pending) {   // a heading note with no verse after it in this chapter: put it on the last verse
        const last = recs[recs.length - 1], b = last.blocks[last.blocks.length - 1];
        b.text += pending;
      }

      // the notes: find each one's verse (the record holding its marker) and its text
      for (const n of pendingNotes) {
        if (!notesFiles.has(n.file)) notesFiles.set(n.file, zip.has(n.file) ? parseNotes(await zip.text(n.file)) : new Map());
        let text = notesFiles.get(n.file).get(n.src);
        if (text === undefined) { warn(`${n.id}: note ${n.src} not found in ${n.file}`); text = ""; }
        const mk = `{n|${n.id}}`;
        const r = n.rec || recs.find((x) => x.blocks.some((b) => b.text.includes(mk)));
        // a note on a heading: the heading itself is not kept, so the note says which one it was
        if (n.heading) { text = `{i|On the heading} “${n.heading.text}”\n${text}`; report.headingNotes++; }
        notesOut.push({ id: n.id, ref: r ? `${book.code}.${r.c}.${r.v}` : `${book.code}.${chapter}.1`, text });
      }
    }

    // records: one prose block -> "text"; each verse's place in the KJV
    const order = BOOKS.map((b) => b[1]).filter((c) => books.has(c));
    // a verse number with no text is a verse the NET leaves out (Acts 24:7; its note on 24:6 says why)
    report.omitted = [];
    for (const code of order) {
      const b = books.get(code);
      b.records = b.records.filter((r) => r.blocks.length || !report.omitted.push(`${code}.${r.c}.${r.v}`));
      for (const r of b.records) {
        const ref = `${code}.${r.c}.${r.v}`;
        r.at = r.role === "title" ? [] : KJV_FIXED[ref] || [ref];
        if (r.blocks.length === 1 && r.blocks[0].type === "prose") { r.text = r.blocks[0].text; delete r.blocks; }
      }
    }
    report.verses -= report.omitted.length;
    for (const n of notesOut) if (!n.text) warn(`${n.id}: empty note`);
    report.notes = notesOut.length;

    const manifest = {
      format: "wordaligned-pack", version: 2, canon: "bible", kind: "translation", role: "translation", id: "bible-net-en",
      title: "New English Translation", abbreviation: "NET", translator: "NET Bible translators",
      language: "en", versification: "native",
      copyright: `NET Bible® ${epub.title.replace(/^NET Bible\s*/, "")}, ${(epub.rights || "Copyright 1996–2019, Biblical Studies Press").replace(/(\d{4})-(\d{4})/, "$1–$2")}, L.L.C. Notes included. Personal use only.`,
      notes_label: "NET notes",
      books: order.map((code) => {
        const b = books.get(code);
        return { code, name: b.name, title: { main: b.name }, byline: null, chapter_label: code === "PSA" ? "Psalm" : "Chapter" };
      }),
    };
    return { manifest, books: order.map((code) => ({ code, records: books.get(code).records })), notes: notesOut, report };
  }

  // ---------- checks the browser can make (Node runs biblepack.py validate as well) ----------

  function check(r) {
    const problems = [], ids = new Set(r.notes.map((n) => n.id)), used = new Set();
    const balanced = (s) => {
      let d = 0;
      for (let i = 0; i < s.length; i++) {
        if (s[i] === "\\") { i++; continue; }
        if (s[i] === "{") { if (!/^\{(i|sc|n)\|/.test(s.slice(i, i + 4))) return false; d++; }
        else if (s[i] === "}") { if (--d < 0) return false; }
      }
      return d === 0;
    };
    for (const b of r.books) for (const rec of b.records) {
      for (const t of rec.blocks ? rec.blocks.map((x) => x.text) : [rec.text]) {
        if (!balanced(t)) problems.push(`${b.code}.${rec.c}.${rec.v}: unbalanced markup`);
        for (const m of t.matchAll(/\{n\|([^}]*)\}/g)) { used.add(m[1]); if (!ids.has(m[1])) problems.push(`${b.code}.${rec.c}.${rec.v}: no note ${m[1]}`); }
      }
    }
    for (const n of r.notes) {
      if (!balanced(n.text)) problems.push(`note ${n.id}: unbalanced markup`);
      if (!used.has(n.id)) problems.push(`note ${n.id}: never marked in the text`);
    }
    return problems;
  }

  // ---------- public ----------

  async function convert(buf) {
    const zip = readZip(buf), epub = await readEpub(zip);
    if (!/^NET Bible\b/.test(epub.title)) {
      throw new Error(`This EPUB is “${epub.title || "untitled"}”. This tool knows only the NET Bible EPUB from bible.org (NETBIBLE21.epub) so far.`);
    }
    const r = await convertNet(zip, epub);
    r.report.problems = check(r);
    return r;
  }

  const jsonl = (rows) => rows.map((x) => JSON.stringify(x)).join("\n") + "\n";
  function files(r) {
    return [["manifest.json", JSON.stringify(r.manifest, null, 1)],
      ...r.books.map((b) => [`books/${b.code}.jsonl`, jsonl(b.records)]),
      ["notes.jsonl", jsonl(r.notes)]];
  }
  const pack = (r) => writeZip(files(r));

  // the zip, XHTML and markup helpers are shared with lds2biblepack.js
  const api = { convert, pack, files, readZip, writeZip, readEpub, tokens, Inline, escText, smallCaps, check, BOOKS };
  if (typeof module === "object" && module.exports) module.exports = api;
  else root.Epub2Biblepack = api;

  // ---------- command line ----------
  if (typeof require === "function" && typeof module === "object" && require.main === module) {
    const fs = require("fs"), path = require("path");
    const args = process.argv.slice(2), opt = (k) => { const i = args.indexOf(k); return i >= 0 ? args.splice(i, 2)[1] : null; };
    const out = opt("-o"), folder = opt("--folder");
    if (args.length !== 1) { console.error("usage: node epub2biblepack.js BOOK.epub [-o OUT.scripturepack] [--folder DIR]"); process.exit(2); }
    (async () => {
      const r = await convert(fs.readFileSync(args[0]));
      const rp = r.report;
      console.log(`${rp.books} books, ${rp.chapters} chapters, ${rp.verses} verses, ${rp.titles} psalm titles, ${rp.notes} notes (${rp.headingNotes} on headings)`);
      if (rp.omitted.length) console.log(`left out by the translation: ${rp.omitted.join(", ")}`);
      for (const s of rp.warnings) console.log("warning: " + s);
      for (const s of rp.problems.slice(0, 50)) console.log("problem: " + s);
      if (folder) {
        fs.rmSync(folder, { recursive: true, force: true });
        for (const [name, text] of files(r)) { fs.mkdirSync(path.dirname(path.join(folder, name)), { recursive: true }); fs.writeFileSync(path.join(folder, name), text); }
        console.log("wrote " + folder);
      }
      const dest = out || (folder ? null : r.manifest.id + ".scripturepack");
      if (dest) { fs.writeFileSync(dest, await pack(r)); console.log("wrote " + dest); }
      process.exit(rp.problems.length ? 1 : 0);
    })().catch((e) => { console.error(e.message); process.exit(1); });
  }
})(typeof self !== "undefined" ? self : this);
