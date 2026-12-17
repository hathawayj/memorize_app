/* lds2biblepack.js: turn the scripture EPUBs of The Church of Jesus Christ of Latter-day Saints into
   .scripturepack files, in a web browser or in Node. Needs epub2biblepack.js (loaded first in a browser).

   The EPUBs are free to download from churchofjesuschrist.org (Translations and Downloads). In English:
     Old Testament, New Testament, Book of Mormon, and Doctrine and Covenants (one EPUB that also holds
     the Pearl of Great Price): the 2013 edition, with every footnote. Give any of them, in any order.
     Standard Works: all four books in one EPUB, but an older edition with no footnotes.
   The Holy Bible EPUB is not read: use the Old and New Testament EPUBs, which hold the same text.
   Also Spanish, French, Portuguese, German, Samoan and Tongan: lds-bom-es and so on, with names and
   titles from the e-book, both the EPUBs that keep one file for each chapter and the print-style Book
   of Mormon ones (Spanish, Tongan). A chapter a package holds in some other language is left out.
   Their text, headings and footnotes are © Intellectual Reserve, Inc.: the packs are for your own use.
   Nothing is uploaded; the conversion runs where this file runs.

   Makes up to four packs, the same as Word Aligned's own:
     bible-kjv-2013-en    the Bible (King James Version) with the LDS footnotes     (base, KJV numbering)
     lds-bom-2013-en      Book of Mormon
     lds-dc-2013-en       Doctrine and Covenants, with the Official Declarations
     lds-pogp-2013-en     Pearl of Great Price
   Books that come only from the Standard Works EPUB are named 2011, so they sit beside today's.
   Given by itself, that EPUB makes no Bible pack: it would replace the one with footnotes.

   Browser:  <script src="epub2biblepack.js"></script><script src="lds2biblepack.js"></script>
             const r = await Lds2Biblepack.convert([arrayBuffer, …]);   // r.packs: [{manifest, books, notes, report}]
             const bytes = await Lds2Biblepack.pack(r.packs[0]);          // a .scripturepack (a zip), Uint8Array
   Node 18+: node lds2biblepack.js FILE.epub [FILE.epub …] [-d OUT_DIR] [--folder]

   The 2013 EPUBs, one XHTML file per chapter (<html data-uri="/scriptures/bofm/1-ne/1">):
     <header>  p.subtitle (under a book's title)  p.intro (a book's preface, a heading inside a book,
               a psalm's title)  p.study-intro (D&C headnote, "Comprising chapters …")  p.title-number
               p.study-summary (the italic chapter summary)
     <div class="body-block">  p.verse > span.verse-number; a.study-note-ref > sup.marker "a" + word;
               span.clarity-word (KJV italics); span.deity-name > span.small-caps (LORD); span.para-mark ¶
               section > header (Psalm 119's letters, JS—H's summaries between verses)
               Official Declarations: plain paragraphs. closing-block: "The End of the Prophets", signatures.
     <footer class="study-notes">  li#note1a > p.label-group + p (the note; <small>TG</small>)
   The Standard Works EPUB (Text/…/06897_000_1-ne_001.xhtml): h2 chapter, h2 a book's preface, h3 the
   summary (D&C: the headnote, then h4 the summary), p > span (verse number), <i> (KJV italics).
*/
(function (root) {
  "use strict";
  const E = typeof module === "object" && module.exports ? require("./epub2biblepack.js") : root.Epub2Biblepack;
  if (!E) throw new Error("lds2biblepack.js needs epub2biblepack.js loaded first.");
  const { readZip, writeZip, readEpub, tokens, Inline, escText, smallCaps, check } = E;

  // ---------- the books: [slug in the EPUB, code, name, [title above, title], subtitle] ----------

  const BIBLE = [
    ["gen", "GEN", "Genesis", ["The First Book of Moses, called", "Genesis"]],
    ["ex", "EXO", "Exodus", ["The Second Book of Moses, called", "Exodus"]],
    ["lev", "LEV", "Leviticus", ["The Third Book of Moses, called", "Leviticus"]],
    ["num", "NUM", "Numbers", ["The Fourth Book of Moses, called", "Numbers"]],
    ["deut", "DEU", "Deuteronomy", ["The Fifth Book of Moses, called", "Deuteronomy"]],
    ["josh", "JOS", "Joshua", ["The Book of", "Joshua"]], ["judg", "JDG", "Judges", ["The Book of", "Judges"]],
    ["ruth", "RUT", "Ruth", ["The Book of", "Ruth"]],
    ["1-sam", "1SA", "1 Samuel", ["The First Book of", "Samuel"]], ["2-sam", "2SA", "2 Samuel", ["The Second Book of", "Samuel"]],
    ["1-kgs", "1KI", "1 Kings", ["The First Book of the", "Kings"]], ["2-kgs", "2KI", "2 Kings", ["The Second Book of the", "Kings"]],
    ["1-chr", "1CH", "1 Chronicles", ["The First Book of the", "Chronicles"]],
    ["2-chr", "2CH", "2 Chronicles", ["The Second Book of the", "Chronicles"]],
    ["ezra", "EZR", "Ezra", [null, "Ezra"]], ["neh", "NEH", "Nehemiah", ["The Book of", "Nehemiah"]],
    ["esth", "EST", "Esther", ["The Book of", "Esther"]], ["job", "JOB", "Job", ["The Book of", "Job"]],
    ["ps", "PSA", "Psalms", ["The Book of", "Psalms"]], ["prov", "PRO", "Proverbs", ["The", "Proverbs"]],
    ["eccl", "ECC", "Ecclesiastes", [null, "Ecclesiastes"], "or, The Preacher"],
    ["song", "SNG", "Song of Solomon", ["The", "Song of Solomon"]],
    ["isa", "ISA", "Isaiah", ["The Book of the Prophet", "Isaiah"]], ["jer", "JER", "Jeremiah", ["The Book of the Prophet", "Jeremiah"]],
    ["lam", "LAM", "Lamentations", ["The", "Lamentations"], "of Jeremiah"],
    ["ezek", "EZK", "Ezekiel", ["The Book of the Prophet", "Ezekiel"]], ["dan", "DAN", "Daniel", ["The Book of", "Daniel"]],
    ["hosea", "HOS", "Hosea", [null, "Hosea"]], ["joel", "JOL", "Joel", [null, "Joel"]], ["amos", "AMO", "Amos", [null, "Amos"]],
    ["obad", "OBA", "Obadiah", [null, "Obadiah"]], ["jonah", "JON", "Jonah", [null, "Jonah"]], ["micah", "MIC", "Micah", [null, "Micah"]],
    ["nahum", "NAM", "Nahum", [null, "Nahum"]], ["hab", "HAB", "Habakkuk", [null, "Habakkuk"]],
    ["zeph", "ZEP", "Zephaniah", [null, "Zephaniah"]], ["hag", "HAG", "Haggai", [null, "Haggai"]],
    ["zech", "ZEC", "Zechariah", [null, "Zechariah"]], ["mal", "MAL", "Malachi", [null, "Malachi"]],
    ["matt", "MAT", "Matthew", ["The Gospel according to St", "Matthew"]], ["mark", "MRK", "Mark", ["The Gospel according to St", "Mark"]],
    ["luke", "LUK", "Luke", ["The Gospel according to St", "Luke"]], ["john", "JHN", "John", ["The Gospel according to St", "John"]],
    ["acts", "ACT", "Acts", ["The Acts of the", "Apostles"]],
    ["rom", "ROM", "Romans", ["The Epistle of Paul the Apostle to the", "Romans"]],
    ["1-cor", "1CO", "1 Corinthians", ["The First Epistle of Paul the Apostle to the", "Corinthians"]],
    ["2-cor", "2CO", "2 Corinthians", ["The Second Epistle of Paul the Apostle to the", "Corinthians"]],
    ["gal", "GAL", "Galatians", ["The Epistle of Paul the Apostle to the", "Galatians"]],
    ["eph", "EPH", "Ephesians", ["The Epistle of Paul the Apostle to the", "Ephesians"]],
    ["philip", "PHP", "Philippians", ["The Epistle of Paul the Apostle to the", "Philippians"]],
    ["col", "COL", "Colossians", ["The Epistle of Paul the Apostle to the", "Colossians"]],
    ["1-thes", "1TH", "1 Thessalonians", ["The First Epistle of Paul the Apostle to the", "Thessalonians"]],
    ["2-thes", "2TH", "2 Thessalonians", ["The Second Epistle of Paul the Apostle to the", "Thessalonians"]],
    ["1-tim", "1TI", "1 Timothy", ["The First Epistle of Paul the Apostle to", "Timothy"]],
    ["2-tim", "2TI", "2 Timothy", ["The Second Epistle of Paul the Apostle to", "Timothy"]],
    ["titus", "TIT", "Titus", ["The Epistle of Paul to", "Titus"]], ["philem", "PHM", "Philemon", ["The Epistle of Paul to", "Philemon"]],
    ["heb", "HEB", "Hebrews", ["The Epistle of Paul the Apostle to the", "Hebrews"]],
    ["james", "JAS", "James", ["The General Epistle of", "James"]],
    ["1-pet", "1PE", "1 Peter", ["The First Epistle General of", "Peter"]], ["2-pet", "2PE", "2 Peter", ["The Second Epistle General of", "Peter"]],
    ["1-jn", "1JN", "1 John", ["The First Epistle General of", "John"]], ["2-jn", "2JN", "2 John", ["The Second Epistle of", "John"]],
    ["3-jn", "3JN", "3 John", ["The Third Epistle of", "John"]], ["jude", "JUD", "Jude", ["The General Epistle of", "Jude"]],
    ["rev", "REV", "Revelation", ["The Revelation of", "St John the Divine"]],
  ];
  const LDS = [
    ["1-ne", "1NE", "1 Nephi", ["The First Book of", "Nephi"], "His Reign and Ministry"],
    ["2-ne", "2NE", "2 Nephi", ["The Second Book of", "Nephi"]], ["jacob", "JAC", "Jacob", ["The Book of", "Jacob"]],
    ["enos", "ENS", "Enos", ["The Book of", "Enos"]], ["jarom", "JAR", "Jarom", ["The Book of", "Jarom"]],
    ["omni", "OMN", "Omni", ["The Book of", "Omni"]], ["w-of-m", "WOM", "Words of Mormon", ["The", "Words of Mormon"]],
    ["mosiah", "MSH", "Mosiah", ["The Book of", "Mosiah"]], ["alma", "ALM", "Alma", ["The Book of", "Alma"]],
    ["hel", "HEL", "Helaman", ["The Book of", "Helaman"]], ["3-ne", "3NE", "3 Nephi", ["Third Nephi", "The Book of Nephi"]],
    ["4-ne", "4NE", "4 Nephi", ["Fourth Nephi", "The Book of Nephi"], "Who Is the Son of Nephi—One of the Disciples of Jesus Christ"],
    ["morm", "MRM", "Mormon", ["The Book of", "Mormon"]], ["ether", "ETH", "Ether", ["The Book of", "Ether"]],
    ["moro", "MRO", "Moroni", ["The Book of", "Moroni"]],
    ["dc", "DAC", "Doctrine and Covenants", ["The", "Doctrine and Covenants"]],
    ["od", "OFD", "Official Declarations", [null, "Official Declarations"]],
    ["moses", "MOS", "Moses", ["Selections from the", "Book of Moses"]],
    ["abr", "ABR", "Abraham", ["The Book of", "Abraham"], "Translated from the Papyrus, by Joseph Smith"],
    ["js-m", "JSM", "Joseph Smith—Matthew", [null, "Joseph Smith—Matthew"]],
    ["js-h", "JSH", "Joseph Smith—History", [null, "Joseph Smith—History"], "Extracts from the History of Joseph Smith, the Prophet"],
    ["a-of-f", "AOF", "Articles of Faith", ["The", "Articles of Faith"], "of The Church of Jesus Christ of Latter-day Saints"],
  ];
  const BOOK = new Map([...BIBLE.map((b) => [b[0], { bible: true, b }]), ...LDS.map((b) => [b[0], { bible: false, b }])]);
  const ORDER = [...BIBLE, ...LDS].map((b) => b[1]);
  const LABEL = { PSA: "Psalm", DAC: "Section", OFD: "Declaration" };
  // Abraham's facsimiles are printed before these verses (the EPUB puts them after chapter 5)
  const FACSIMILE_BEFORE = { 1: "1:1", 2: "3:23", 3: "5:6" };

  // ---------- languages ----------
  // What can be added, and what each calls itself (the column's short name). English keeps the names
  // above; another language's book names and titles are read from its own e-book.
  const LANGS = { en: "English", es: "Español", fr: "Français", pt: "Português", de: "Deutsch", sm: "Gagana Sāmoa", to: "Lea faka-Tonga" };
  // the Church's own Bibles that come as e-books, besides the English
  const BIBLES = { es: { id: "bible-rv-2009-es", title: "Santa Biblia (Reina-Valera 2009)", short: "RV 2009" },
    pt: { id: "bible-almeida-2015-pt", title: "Bíblia Sagrada (Almeida 2015)", short: "Almeida" } };
  // where those Bibles number a verse differently from the King James
  const BIBLE_AT = { es: { "3JN.1.15": ["3JN.1.14"] },
    pt: { "1SA.20.43": ["1SA.20.42"], "2CO.13.12": ["2CO.13.12", "2CO.13.13"], "2CO.13.13": ["2CO.13.14"], "3JN.1.15": ["3JN.1.14"] } };
  // the e-books name a language "deu" or "de", "spa" or "es"
  const ISO = { eng: "en", spa: "es", fra: "fr", fre: "fr", por: "pt", deu: "de", ger: "de", smo: "sm", ton: "to", dan: "da", rus: "ru", jpn: "ja" };
  const langOf = (s) => { const k = String(s || "").toLowerCase().split("-")[0]; return ISO[k] || k; };
  const langName = (code) => { try { return new Intl.DisplayNames(["en"], { type: "language" }).of(code); } catch (_) { return code; } };

  // ---------- a small XHTML tree (the EPUBs are well-formed XML) ----------

  function parse(xhtml) {
    const top = { name: "#root", attrs: {}, kids: [] }, stack = [top];
    for (const tk of tokens(xhtml)) {
      const cur = stack[stack.length - 1];
      if (tk.t === "open") {
        const n = { name: tk.name, attrs: tk.attrs, kids: [] };
        cur.kids.push(n); stack.push(n);
      } else if (tk.t === "close") {
        for (let i = stack.length - 1; i > 0; i--) if (stack[i].name === tk.name) { stack.length = i; break; }
      } else cur.kids.push(tk.s);
    }
    return top;
  }
  const has = (n, c) => typeof n === "object" && (" " + (n.attrs.class || "") + " ").includes(" " + c + " ");
  const textOf = (n) => typeof n === "string" ? n : n.kids.map(textOf).join("");
  function find(n, test, out = []) {
    if (typeof n !== "object") return out;
    if (test(n)) out.push(n);
    else for (const k of n.kids) find(k, test, out);
    return out;
  }

  // Some of the e-books have had every class replaced by the maker's own ("calibre3", and "subtitle"
  // on every paragraph). The ids are kept (p1, title_number1, ldsBACK_note1a), so put back the classes
  // the reading below goes by.
  const FRONT = { title1: "", subtitle1: "subtitle", intro1: "intro", title_number1: "title-number", study_intro1: "study-intro", study_summary1: "study-summary" };
  const elements = (n) => n.kids.filter((k) => typeof k === "object");
  // (a later part of a chapter has its own heading and summary: title2, study_summary2 …)
  const front = (id) => (Object.hasOwn(FRONT, id) ? FRONT[id] : /^title\d+$/.test(id) ? "" : /^study_summary\d+$/.test(id) ? "study-summary" : null);
  function restore(doc) {
    // (the Spanish and Portuguese Bibles keep the body-block but not the verses' class)
    const bare = (n) => n.name === "p" && /^p\d+$/.test(n.attrs.id || "") && /^\s*\d+\s*$/.test(textOf(elements(n)[0] || ""));
    if (find(doc, (n) => has(n, "verse")).length || (find(doc, (n) => has(n, "body-block")).length && !find(doc, bare).length)) return doc;
    const body = find(doc, (n) => n.name === "body")[0];
    if (!body) return doc;
    (function walk(n) {
      for (const k of elements(n)) {
        const id = k.attrs.id || "", keep = ["marker", "dominant", "subordinate"].filter((c) => has(k, c));
        let role = "";
        if (k.name === "p" && /^p\d+$/.test(id)) {
          const num = elements(k)[0];
          if (num && num.name === "span" && /^\s*\d+\s*$/.test(textOf(num))) { role = "verse"; num.attrs.restored = "verse-number"; }
          // poetry's lines lost their class too: each is a bare span, with no space before it
          k.kids = k.kids.flatMap((x, i) => {
            const before = k.kids[i - 1];
            const line = i && x.name === "span" && /^[\p{L}¿¡“‘«]/u.test(textOf(x)) &&
              (before.name === "span" || (typeof before === "string" && /[:;,.!?»”’]$/.test(before)));
            const after = i && typeof x === "string" && before.name === "span" && /[:;,.!?»”’]$/.test(textOf(before)) && /^[\p{L}¿¡“‘«]/u.test(x);
            return line || after ? [" ", x] : [x];
          });
        } else if (front(id) !== null) role = front(id);
        else if (k.name === "a" && /^ldsBACK_note/.test(id)) role = "study-note-ref";
        else if (k.name === "footer") role = "study-notes";
        else if (k.name === "ul" && n.name !== "footer" && !elements(k).some((li) => /^note/.test(li.attrs.id || ""))) role = "symbol";   // JS—H's long note to "*"
        else if (k.name === "div") role = "closing-block";                 // read through, not as one paragraph
        else if (k.name === "p" && n.name === "li" && !id) role = "label-group";
        walk(k);
        k.attrs.class = [role, ...keep, k.attrs.restored || ""].filter(Boolean).join(" ");
      }
    })(body);
    // the chapter's opening lines, loose in the flattened files, go back into headers
    (function wrap(n) {
      let head = null;
      n.kids = n.kids.reduce((out, k) => {
        if (typeof k !== "object") { out.push(k); return out; }
        if (k.name !== "header" && front(k.attrs.id || "") !== null) {
          if (!head) out.push(head = { name: "header", attrs: {}, kids: [] });
          head.kids.push(k);
        } else { head = null; wrap(k); out.push(k); }
        return out;
      }, []);
    })(body);
    body.attrs.class = "body-block";
    return doc;
  }

  // ---------- one book's records and notes ----------

  class Book {
    constructor(code, info) {
      this.code = code; this.info = info; this.records = []; this.notes = []; this.ids = new Set();
      this.byline = info.b[4] || null; this.chapters = 0; this.verses = 0; this.facsimiles = [];
      this.lang = "en"; this.name = null; this.main = null; this.work = "";
    }
    noteId(c, v, letter) {
      let id = `${this.code}.${c}.${v}.${letter}`;
      for (let k = 2; this.ids.has(id); k++) id = `${this.code}.${c}.${v}.${letter}${k}`;
      this.ids.add(id);
      return id;
    }
  }

  // A run of inline content, written into an Inline. ctx.marker(a) makes a note marker for a footnoted word.
  function inline(n, w, ctx) {
    if (typeof n === "string") { w.text(ctx.upper ? n.toUpperCase() : n); return; }
    const k = n.name;
    if (has(n, "verse-number") || has(n, "page-break") || has(n, "marker") || k === "img") return;
    if (has(n, "para-mark")) { if (ctx.verse) ctx.verse.para = true; return; }
    if (k === "br") { w.text(" "); return; }
    if (has(n, "study-note-ref") || has(n, "note-ref")) {
      const id = ctx.marker && ctx.marker(n);
      if (id) w.raw(`{n|${id}}`);
      for (const c of n.kids) if (!has(c, "marker")) inline(typeof c === "string" && id && id.endsWith(".*") ? c.replace("*", "") : c, w, ctx);
      return;
    }
    if (has(n, "small-caps")) {             // "Lord" -> L{sc|ORD}; a footnoted "Lord" keeps its marker
      const sc = (x) => {
        if (typeof x === "string") w.raw(smallCaps(x));
        else if (has(x, "study-note-ref")) { const id = ctx.marker && ctx.marker(x); if (id) w.raw(`{n|${id}}`); x.kids.filter((c) => !has(c, "marker")).forEach(sc); }
        else if (!has(x, "marker")) x.kids.forEach(sc);
      };
      n.kids.forEach(sc);
      return;
    }
    if (k === "small") { w.raw(`{sc|${escText(textOf(n).toUpperCase())}}`); return; }
    if (has(n, "uppercase")) {               // "JESUS", "I AM THAT I AM": a footnoted word keeps its marker
      ctx.upper = (ctx.upper || 0) + 1;
      for (const c of n.kids) inline(c, w, ctx);
      ctx.upper--;
      return;
    }
    if (has(n, "answer") || has(n, "line")) w.text(" ");
    const it = k === "em" || k === "i" || has(n, "clarity-word") || has(n, "translit");
    if (it) w.openItalic();
    for (const c of n.kids) inline(c, w, ctx);
    if (it) w.closeItalic();
  }
  function para(n, ctx, italic) {
    const w = new Inline();
    if (italic) w.openItalic();
    inline(n, w, ctx);
    if (italic) w.closeItalic();
    return w.finish();
  }

  // a title record (role "title") from [text, …]: shown before verse v, or opening the chapter (v 0)
  function titleRecord(c, v, paras) {
    paras = paras.filter(Boolean);
    if (!paras.length) return null;
    const r = { c, v, at: [], role: "title" };
    if (paras.length === 1) r.text = paras[0];
    else r.blocks = paras.map((text) => ({ type: "prose", text }));
    return r;
  }
  function addBlock(rec, text) {            // a closing line or signature, after a verse's text
    if (!text) return;
    if (!rec.blocks) { rec.blocks = [{ type: "prose", text: rec.text }]; delete rec.text; }
    rec.blocks.push({ type: "prose", text });
  }

  // ---------- the 2013 EPUBs ----------

  function readChapter(xhtml, book, chapter, warn) {
    const doc = restore(parse(xhtml)), code = book.code, recs = book.records;
    const notesList = find(doc, (n) => n.name === "footer" && has(n, "study-notes"))[0];
    const notes = new Map();                 // the chapter's footnotes, by id ("note1a")
    if (notesList) {
      for (const li of find(notesList, (n) => n.name === "li" && n.attrs.id)) {
        const label = find(li, (n) => has(n, "label-marker"))[0];
        const paras = li.kids.filter((p) => typeof p === "object" && p.name === "p" && !has(p, "label-group"));
        notes.set(li.attrs.id, { letter: label ? textOf(label).trim() : "", text: paras.map((p) => para(p, {})).filter(Boolean).join("\n") });
      }
    }
    let verse = null, opening = [], pending = [], firstVerse = true;
    // some e-books split a declaration over two files: its paragraphs go on counting
    if (code === "OFD") verse = recs.filter((r) => !r.role && r.c === chapter).pop() || null;
    const ctx = {
      verse: null,
      marker(a) {
        const href = (a.attrs.href || "").replace(/^[^#]*#/, ""), note = notes.get(href);
        if (!note) { warn(`${code} ${chapter}: footnote ${href} not found`); return null; }
        const letter = note.letter || textOf(find(a, (n) => has(n, "marker"))[0] || "").trim() || "*";
        const v = verse ? verse.v : 0, id = book.noteId(chapter, v || 1, letter);
        const word = a.kids.filter((c) => !has(c, "marker")).map(textOf).join("").replace(/\*/g, "").trim();
        book.notes.push({ id, ref: `${code}.${chapter}.${v || 1}`, letter, ...(word ? { word } : {}), text: note.text });
        note.used = true;
        return id;
      },
    };
    const head = (n) => {                    // a header's paragraphs, in order
      const out = [];
      for (const p of n.kids) {
        if (typeof p !== "object") continue;
        if (has(p, "title-number") || p.name === "h1") { if (has(p, "title-number")) out.seenNumber = true; continue; }
        if (has(p, "subtitle") && !out.seenNumber && chapter === 1 && !book.records.length) { book.byline = textOf(p).trim(); continue; }
        if (has(p, "subtitle") && code === "ABR" && (chapter === 0 || /^No\./.test(textOf(p).trim()))) continue;
        const italic = has(p, "study-intro") || has(p, "study-summary");
        out.push(para(p, ctx, italic));
      }
      return out;
    };
    const startVerse = (v) => {
      const t = titleRecord(chapter, verse ? v : 0, verse ? pending : [...opening, ...pending]);
      if (t) recs.push(t);
      opening = []; pending = [];
      verse = { c: chapter, v, at: [] };
      ctx.verse = verse;
      recs.push(verse);
      book.verses++;
      firstVerse = false;
    };
    const body = (n) => {
      for (const k of n.kids) {
        if (typeof k !== "object") continue;
        if (k.name === "header") { pending.push(...head(k)); continue; }
        if (k.name === "section" || (k.name === "div" && (has(k, "opening-block") || has(k, "closing-block")))) { body(k); continue; }
        if (k.name === "figure") {           // Abraham's facsimile: its explanation, without the picture
          for (const p of find(k, (x) => x.name === "p")) pending.push(para(p, ctx, has(p, "title")));
          continue;
        }
        if (k.name === "ul" && has(k, "symbol")) {    // JS—H: Oliver Cowdery's account, the note to 1:71's "*"
          book.aside = find(k, (x) => x.name === "p").map((p) => para(p, {})).filter(Boolean).join("\n");
          continue;
        }
        if (k.name !== "p" && k.name !== "div") continue;
        if (has(k, "wide-ellipse")) continue;
        if (has(k, "verse")) {
          const num = find(k, (x) => has(x, "verse-number"))[0];
          const v = num ? parseInt(textOf(num), 10) : NaN;
          if (!(v > 0)) { warn(`${code} ${chapter}: a verse without a number`); continue; }
          startVerse(v);
          verse.text = para(k, ctx);
          continue;
        }
        if (!textOf(k).trim()) continue;      // an empty paragraph
        if (code === "OFD") {                 // a declaration's paragraphs are its verses, in order
          startVerse(verse ? verse.v + 1 : 1);
          verse.text = para(k, ctx);
          continue;
        }
        if (verse) addBlock(verse, para(k, ctx));      // "The End of the Prophets", "Joseph Smith."
        else pending.push(para(k, ctx));
      }
    };
    const header = find(doc, (n) => n.name === "header")[0];
    const bodyBlock = find(doc, (n) => has(n, "body-block"))[0];
    if (header && (!bodyBlock || !find(bodyBlock, (n) => n === header).length)) opening = head(header);
    if (bodyBlock) body(bodyBlock);
    if (opening.length || pending.length) {
      if (verse) addBlock(verse, [...opening, ...pending].join(" "));
      else return { opening: [...opening, ...pending] };     // no verses: a facsimile
    }
    for (const [id, n] of notes) if (!n.used && n.letter !== "*") warn(`${code} ${chapter}: footnote ${id} has no marker`);
    return { firstVerse };
  }

  const plain = (n) => textOf(n).replace(/\s+/g, " ").trim();
  // another language's book: its name from the page titles ("1. Nephi 1"), its full title from the
  // heading over chapter 1
  function ownNames(book, xhtml) {
    if (book.lang === "en") return;
    const title = decodeText(/<title>([\s\S]*?)<\/title>/.exec(xhtml)?.[1] || "");
    book.name ||= title.replace(/[\s\u00a0]*\d+\s*$/, "").trim() || null;
    const h1 = find(parse(xhtml), (n) => n.name === "h1" && n.attrs.id === "title1")[0];
    if (h1) book.main ||= plain(find(h1, (n) => has(n, "dominant") && textOf(n).trim())[0] || h1) || null;
  }
  const decodeText = (s) => textOf(parse(`<t>${s}</t>`)).replace(/\s+/g, " ").trim();

  // a chapter cut into several files (Psalm 119, at its Hebrew letters; its footnotes are in the last)
  async function chapters(zip, spine) {
    const out = [];
    let last = "";
    for (const path of spine) {
      const xhtml = await zip.text(path), uri = /<html[^>]*?\sdata-uri="([^"]+)"/.exec(xhtml)?.[1] || "";
      if (uri && uri === last) {
        const inside = /<body[^>]*>([\s\S]*)<\/body>/.exec(xhtml)?.[1] || "", i = out.length - 1, end = out[i].lastIndexOf("</body>");
        out[i] = out[i].slice(0, end) + inside + out[i].slice(end);
      } else out.push(xhtml);
      last = uri;
    }
    return out;
  }
  async function read2013(zip, epub, books, report, warn, lang) {
    for (const xhtml of await chapters(zip, epub.spine)) {
      const m = /data-uri="\/scriptures\/[\w-]+\/([\w-]+)\/([\w-]+)"/.exec(xhtml);
      if (!m) continue;                                      // title pages, introductions, lists
      const info = BOOK.get(m[1]);
      if (!info) continue;
      // a package can hold another language too (the German D&C e-book has the Danish Pearl of Great Price)
      const own = /<html[^>]*?\slang="([^"]+)"/.exec(xhtml)?.[1];
      if (own && langOf(own) !== lang) {
        const s = `${langName(lang)} e-book: the chapters in ${langName(langOf(own))} were left out.`;
        if (!report.leftOut.includes(s)) report.leftOut.push(s);
        warn(s);
        continue;
      }
      const code = info.b[1];
      if (!books.has(code)) {
        const b = new Book(code, info);
        b.lang = lang;
        if (lang !== "en") b.byline = null;
        b.work = epub.title;
        books.set(code, b);
      }
      const book = books.get(code);
      const fac = /^fac-(\d+)$/.exec(m[2]);
      if (fac) {                                             // Abraham's facsimiles: placed where they are printed
        const r = readChapter(xhtml, book, 0, warn);
        let heading = `A Facsimile from the Book of Abraham, No. ${fac[1]}`;
        if (lang !== "en") {
          const front = find(restore(parse(xhtml)), (n) => n.attrs.id === "title1" || n.attrs.id === "subtitle1");
          heading = front.map(plain).filter(Boolean).join(", ") || String(fac[1]);
        }
        book.facsimiles.push({ n: +fac[1], paras: [`{i|${escText(heading)}}`, ...(r.opening || [])] });
        continue;
      }
      const chapter = +m[2];
      if (!(chapter > 0)) continue;
      book.chapters++;
      ownNames(book, xhtml);
      readChapter(xhtml, book, chapter, warn);
    }
    report.footnotes = true;
  }

  // ---------- the print-style EPUBs (the Spanish and Tongan Book of Mormon) ----------
  // A page holds many chapters: h1 opens a book, h2 a chapter, and each verse is a paragraph that
  // starts with its number (Tongan leaves a chapter's 1 unprinted). A heading over several chapters
  // is printed before the first one, under a ruled line. Footnotes are blocks at the foot
  // of a page, found by the id a marker links to. The books' short names are the Contents page's.

  const BOM = "1-ne 2-ne jacob enos jarom omni w-of-m mosiah alma hel 3-ne 4-ne morm ether moro".split(" ");
  const BOM_CHAPTERS = [22, 33, 7, 1, 1, 1, 1, 29, 63, 16, 30, 1, 9, 15, 10];
  const elementsOf = (n) => n.kids.filter((k) => typeof k === "object");
  const isFootnote = (n) => n.attrs["epub:type"] === "footnote";
  const noterefs = (n) => find(n, (x) => x.name === "a" && x.attrs.role === "doc-noteref");

  // box.w is what is being written: ctx.split may close it and start the next verse's
  function printInline(n, box, ctx) {
    const w = box.w;
    if (typeof n === "string") {
      const at = ctx.split && ctx.split(n);
      if (!at) { w.text(n); return; }
      w.text(n.slice(0, at.index));
      ctx.cut(box);
      return printInline(n.slice(at.index + at[0].length), box, ctx);
    }
    if (n.name === "br") { w.text(" "); return; }
    if (n.name === "img") return;
    const ref = n.name === "a" && n.attrs.role === "doc-noteref" ? n : null;
    // (a marker is wrapped in raised, bold, italic spans of its own: only the marker is wanted)
    const only = ref || (noterefs(n).length === 1 && textOf(n).trim() === textOf(noterefs(n)[0]).trim() ? noterefs(n)[0] : null);
    if (only) { const id = ctx.marker && ctx.marker(only); if (id) w.raw(`{n|${id}}`); return; }
    if (has(n, "smallcaps")) { w.raw(smallCaps(textOf(n))); return; }
    const it = n.name === "i" || n.name === "em";
    if (it) w.openItalic();
    for (const c of n.kids) printInline(c, box, ctx);
    if (it) box.w.closeItalic();
  }
  function printPara(kids, ctx, italic) {
    const box = { w: new Inline() };
    if (italic) box.w.openItalic();
    for (const k of kids) printInline(k, box, ctx);
    if (italic) box.w.closeItalic();
    return box.w.finish();
  }

  async function readPrint(zip, epub, books, report, warn, lang) {
    const pages = [], names = [], notes = new Map();
    for (const path of epub.spine) {
      const xhtml = await zip.text(path);
      if (/contents/i.test(path.split("/").pop())) {        // one link a book, to its first page
        for (const a of find(parse(xhtml), (n) => n.name === "a" && /_Chapter\d/.test(n.attrs.href || ""))) names.push(plain(a));
        continue;
      }
      if (/_Chapter\d/.test(path)) pages.push(parse(xhtml));
    }
    for (const doc of pages) for (const block of find(doc, isFootnote)) {
      let note = null;
      for (const p of elementsOf(block).filter((k) => k.name === "p")) {
        const at = p.kids.findIndex((k) => typeof k === "object" && find(k, (x) => x.attrs.role === "doc-backlink").length);
        if (at >= 0) {                                       // what comes before the marker is where it is from
          const link = find(p.kids[at], (x) => x.attrs.role === "doc-backlink")[0];
          note = { letter: textOf(link).trim(), paras: [p.kids.slice(at + 1)] };
          notes.set(link.attrs.id, note);
        } else if (note) note.paras.push(p.kids);
      }
    }
    let book = null, count = 0, chapter = 0, verse = null, before = [], ahead = null, over = false;   // ahead: the next chapter's heading
    const newBook = (h1) => {
      const slug = BOM[count++];
      if (!slug) throw new Error("This e-book has more books than the Book of Mormon.");
      const info = BOOK.get(slug), code = info.b[1];
      book = new Book(code, info);
      Object.assign(book, { lang, byline: null, work: epub.title, name: names[count - 1] || null, main: plain(h1) });
      books.set(code, book);
      chapter = 0; verse = null; before = ahead || []; ahead = null; over = false;
    };
    const ctx = {
      marker(a) {
        const href = (a.attrs.href || "").replace(/^[^#]*#/, ""), note = notes.get(href);
        if (!note) { warn(`${book.code} ${chapter}: footnote ${href} not found`); return null; }
        const v = verse ? verse.v : 1, id = book.noteId(chapter, v, note.letter);
        const text = note.paras.map((kids) => printPara(kids, {})).filter(Boolean).join("\n");
        book.notes.push({ id, ref: `${book.code}.${chapter}.${v}`, letter: note.letter, text });
        return id;
      },
    };
    // (the Tongan e-book prints Mormon 2–9 a second time, after 4 Nephi: a book stops at its last chapter)
    const openChapter = (n) => {
      over = n > BOM_CHAPTERS[count - 1];
      if (over) { const s = `${book.name || book.code}: chapters after ${BOM_CHAPTERS[count - 1]} in the e-book belong to another book, and were left out.`; if (!report.leftOut.includes(s)) report.leftOut.push(s); return; }
      chapter = n; verse = null; book.chapters++;
      before = before.concat(ahead || []); ahead = null;
    };
    // (the Spanish e-book puts a stray "1" before some headings: before all-italic words, or under a rule)
    const italicOne = (p) => /^1\s/.test(plain(p)) &&
      p.kids.every((k) => typeof k === "string" ? /^\s*(1\s*)?$/.test(k) : k.name === "i" || !textOf(k).trim());
    // the paragraphs held back since the book or chapter opened, shown above its first verse
    const flush = () => {
      if (!before.length) return;
      const t = titleRecord(chapter, 0, before.map((p) => printPara(p.kids, ctx, has(p, "noindentch") || has(p, "noindenti")).replace(/^1\s+/, "")));
      if (t) book.records.push(t);
      before = [];
    };
    // Spanish runs some verses on inside a paragraph ("…en tus manos; 13 he aquí…"): the next
    // verse's number, standing by itself before a word, starts that verse
    const writing = {
      marker: ctx.marker,
      split: (text) => new RegExp(`(?<=^|[\\s;:,.!?”’)])${verse.v + 1}[\\s\\u00a0]+(?=[\\p{L}¿¡“‘(]|$)`, "u").exec(text),
      cut(box) {
        verse.text = tidy(box.w.finish());
        newVerse(verse.v + 1);
        box.w = new Inline();
      },
    };
    const tidy = (text) => text.replace(/^\s*(?:\d+[\s\u00a0]+){1,2}/, "").trim();
    const newVerse = (v) => {
      verse = { c: chapter, v, at: [] };
      book.records.push(verse);
      book.verses++;
    };
    const startVerse = (v, p) => {
      flush();
      newVerse(v);
      const opened = verse, box = { w: new Inline() };
      // (the paragraph's own number is taken off before looking for the next one)
      let first = true;
      const own = { ...writing, split: (text) => writing.split(first ? (first = false, text.replace(/^\s*(?:\d+[\s\u00a0]+){1,2}/, (m) => " ".repeat(m.length))) : text) };
      for (const k of p.kids) printInline(k, box, own);
      const text = box.w.finish();
      verse.text = verse === opened ? tidy(text) : text.trim();
    };
    const paragraph = (p) => {
      const words = plain(p);
      if (!words) return;
      if (!chapter && /^\d/.test(words)) openChapter(1);     // a book of one chapter has no heading for it
      const [, a, b] = /^(\d+)\s+(?:(\d+)\s+)?/.exec(words) || [];
      if (!verse) {
        if (italicOne(p)) return before.push(p);
        if (+a === chapter && +b === 1) return startVerse(1, p);
        if (+a === 1) return startVerse(1, p);
        if (+a === 2 && before.length) { const first = before.pop(); startVerse(1, first); return startVerse(2, p); }
        before.push(p);
      } else if (+a > verse.v && +a <= verse.v + 3) {
        // (the Spanish e-book goes from Alma 28:3 to 28:5)
        for (let v = verse.v + 1; v < +a; v++) warn(`${book.code} ${chapter}:${v} is not in the e-book.`);
        startVerse(+a, p);
      } else addBlock(verse, printPara(p.kids, ctx));
    };
    const ruled = (n) => (n.name === "p" || n.name === "figure") && !plain(n) &&
      find(n, (x) => x.name === "img" && /(^|\/)line\.\w+$/.test(x.attrs.src || "")).length > 0;
    const walk = (n) => {
      for (const k of elementsOf(n)) {
        if (isFootnote(k)) continue;
        if (k.name === "h1") newBook(k);
        else if (!book) walk(k);
        else if (k.name === "h2") openChapter(Number((/\d+/.exec(plain(k)) || [])[0]) || chapter + 1);
        else if (ruled(k)) ahead = [];
        else if (k.name === "p") {
          if (ahead && (!/^\d/.test(plain(k)) || /^1\s/.test(plain(k)))) { if (plain(k)) ahead.push(k); }
          else if (!over) paragraph(k);
        } else walk(k);
      }
    };
    for (const doc of pages) walk(doc);
    if (count !== BOM.length) throw new Error(`“${epub.title}” is not laid out like the Church’s print-style Book of Mormon.`);
    report.footnotes = true;
  }

  // ---------- the Standard Works EPUB (older edition, no footnotes) ----------

  async function readStandardWorks(zip, epub, books, report, warn) {
    for (const path of epub.spine) {
      const m = /06897_000_([\w-]+?)_(\d{3})\.xhtml$/.exec(path);
      if (!m) continue;
      const info = BOOK.get(m[1]);
      if (!info) continue;
      const code = info.b[1], chapter = +m[2];
      if (!books.has(code)) books.set(code, new Book(code, info));
      const book = books.get(code), recs = book.records;
      book.older = true;
      book.chapters++;
      const doc = parse(await zip.text(path)), bodyEl = find(doc, (n) => n.name === "body")[0];
      if (!bodyEl) continue;
      let verse = null, pending = [];
      for (const k of bodyEl.kids) {
        if (typeof k !== "object") continue;
        if (k.name === "h1") continue;
        if (k.name === "h2" && /^(CHAPTER|SECTION|PSALM|OFFICIAL DECLARATION)\b/i.test(textOf(k).trim())) continue;
        if (/^h[2-4]$/.test(k.name)) {        // a book's preface; the summary (D&C: headnote, then summary)
          pending.push(quadPara(k, k.name !== "h2"));      // a preface is upright; headnotes and summaries italic
          continue;
        }
        if (k.name !== "p") continue;
        const first = k.kids.find((x) => typeof x === "object" && x.name === "span");
        const v = first ? parseInt(textOf(first), 10) : NaN;
        if (v > 0) {
          const t = titleRecord(chapter, verse ? v : 0, pending);
          if (t) recs.push(t);
          pending = [];
          verse = { c: chapter, v, at: [], text: quadPara(k, false, first) };
          recs.push(verse); book.verses++;
        } else if (!textOf(k).trim()) {
          continue;                          // an empty paragraph
        } else if (code === "OFD") {
          const t = titleRecord(chapter, verse ? verse.v + 1 : 0, pending);
          if (t) recs.push(t);
          pending = [];
          verse = { c: chapter, v: verse ? verse.v + 1 : 1, at: [], text: quadPara(k, false) };
          recs.push(verse); book.verses++;
        } else if (verse) addBlock(verse, quadPara(k, false));
        else pending.push(quadPara(k, false));
      }
      if (pending.length && verse) addBlock(verse, pending.join(" "));
    }
    report.footnotes = false;
    warn("The Standard Works EPUB has no footnotes, and its headings are from an older edition. For the 2013 edition with every footnote, use the Old Testament, New Testament, Book of Mormon, and Doctrine and Covenants EPUBs.");
  }
  // this EPUB drops the space around some italic words ("Blessed<i>are</i>"): put it back
  function quadPara(n, italic, skip) {
    const w = new Inline();
    if (italic) w.openItalic();
    let last = " ";
    const walk = (x) => {
      if (x === skip) return;
      if (typeof x === "string") { x = x.replace(/\*/g, " "); w.text(x); if (x) last = x[x.length - 1]; return; }   // "he*departed"
      if (x.name === "i") {
        const s = textOf(x);
        if (/[\w,;:.’]/.test(last) && /^\w/.test(s)) w.text(" ");
        w.openItalic(); x.kids.forEach(walk); w.closeItalic();
        last = s ? s[s.length - 1] : last;
        const i = n.kids.indexOf(x), next = n.kids[i + 1];
        if (typeof next === "string" && /^\w/.test(next) && /\w$/.test(s)) w.text(" ");
        return;
      }
      if (x.name === "small") { w.raw(`{sc|${escText(textOf(x).toUpperCase())}}`); return; }
      x.kids.forEach(walk);
    };
    n.kids.forEach(walk);
    if (italic) w.closeItalic();
    return w.finish();
  }

  // ---------- the packs ----------

  // the three books published beside the Bible, each its own pack
  const WORKS = [
    ["bom", "Book of Mormon", (code) => !["DAC", "OFD", "MOS", "ABR", "JSM", "JSH", "AOF"].includes(code)],
    ["dc", "Doctrine and Covenants", (code) => ["DAC", "OFD"].includes(code)],
    ["pogp", "Pearl of Great Price", (code) => ["MOS", "ABR", "JSM", "JSH", "AOF"].includes(code)],
  ];

  // Samoan and Tongan split the signature of Official Declaration 1 into two paragraphs: both are its
  // verse 11, and what follows is one less than it is numbered
  function officialAt(book) {
    const verses = book.records.filter((r) => !r.role && r.c === 1);
    if (book.code !== "OFD" || !["sm", "to"].includes(book.lang) || verses.length !== 21) return;
    for (const r of verses) if (r.v > 11) r.at = [`OFD.1.${r.v - 1}`];
  }

  // another language's title for a work, from its e-book's: "Das Buch Mormon", or the two works one
  // e-book holds, "Lehre und Bündnisse | Köstliche Perle", "Doctrina y Convenios y Perla de Gran Precio"
  function workTitle(work, list) {
    const all = list[0].work, parts = all.split("|").map((t) => t.trim());
    if (work === "bom") return parts[0];
    if (parts.length > 1) return parts[work === "dc" ? 0 : 1];
    const dc = list.find((b) => b.code === "DAC")?.name;
    if (work === "dc") return dc || all;
    const at = all.search(/\s(y|e|et|und|and|ma|mo)\s+(?=(La |A )?(Perla?|Pérola|Perle)\b)/);
    return at > 0 ? all.slice(at).replace(/^\s+\S+\s+/, "") : all;
  }

  function finish(books, report, warn, lang) {
    const out = [];
    const all = ORDER.filter((c) => books.has(`${lang}.${c}`)).map((c) => books.get(`${lang}.${c}`));
    const english = lang === "en";
    const bibles = all.filter((b) => b.info.bible), others = all.filter((b) => !b.info.bible);
    // only the older e-book: its Bible has no footnotes and would replace one that does
    const older = all.every((b) => b.older);
    if (older && bibles.length && others.length) warn("No Bible pack is made from the Standard Works EPUB by itself: use the Old and New Testament EPUBs, which have the footnotes.");
    const groups = [[null, older && others.length ? [] : bibles], ...WORKS.map((w) => [w, others.filter((b) => w[2](b.code))])];
    for (const [work, list] of groups) {
      if (!list.length) continue;
      // another language's Bible: only the ones that have been tried
      if (!work && !english && !BIBLES[lang]) { warn(`Bibles in ${langName(lang)} can’t be added yet.`); continue; }
      const notes = [];
      for (const b of list) {
        // JS—H: Oliver Cowdery's account is the note to the "*" that ends 1:71
        if (b.aside) {
          const r = b.records.find((x) => !x.role && (x.text || "").endsWith("*"));
          if (r) { r.text = r.text.slice(0, -1) + `{n|${b.code}.${r.c}.${r.v}.*}`; b.notes.push({ id: `${b.code}.${r.c}.${r.v}.*`, ref: `${b.code}.${r.c}.${r.v}`, letter: "*", text: b.aside }); }
          else addBlock(b.records[b.records.length - 1], b.aside);
        }
        for (const f of b.facsimiles.sort((x, y) => x.n - y.n)) {
          const at = FACSIMILE_BEFORE[f.n], i = at ? b.records.findIndex((r) => !r.role && `${r.c}:${r.v}` === at) : -1;
          const [c, v] = i >= 0 ? at.split(":").map(Number) : [b.records[b.records.length - 1].c, b.records[b.records.length - 1].v];
          const t = titleRecord(c, v, f.paras);
          if (i >= 0) b.records.splice(i, 0, t);         // just before the verse
          else b.records.push(t);
        }
        const moved = (b.info.bible && BIBLE_AT[lang]) || {};
        for (const r of b.records) if (!r.role) r.at = moved[`${b.code}.${r.c}.${r.v}`] || [`${b.code}.${r.c}.${r.v}`];
        officialAt(b);
        notes.push(...b.notes);
        report.books++; report.chapters += b.chapters; report.verses += b.verses; report.notes += b.notes.length;
      }
      const lettered = notes.length ? { notes_label: "LDS footnotes", notes_style: "letters" } : {};
      // the year published, which is also the pack's short name
      const year = list.every((b) => b.older) ? "2011" : "2013";
      const manifest = !work ? {
        format: "wordaligned-pack", version: 2, canon: "bible", kind: "base", role: "translation", id: "bible-kjv-2013-en", title: "King James Version", abbreviation: "KJV 2013",
        translator: "King James translators (1611)", language: "en", versification: "canon", ...lettered,
        copyright: "KJV text public domain (outside the UK). Chapter summaries" + (notes.length ? " and footnotes" : "") +
          " as published by The Church of Jesus Christ of Latter-day Saints, © Intellectual Reserve, Inc. Personal use only.",
      } : {
        format: "wordaligned-pack", version: 2, canon: "lds", kind: "translation", role: "edition", id: `lds-${work[0]}-${year}-en`,
        title: `${work[1]} (${year})`, abbreviation: year,
        translator: "Joseph Smith", language: "en", versification: "native", ...lettered,
        copyright: "Text, headings, chapter summaries" + (notes.length ? " and footnotes" : "") +
          " as published by The Church of Jesus Christ of Latter-day Saints, © Intellectual Reserve, Inc. Personal use only.",
      };
      if (!work && !english) {
        const b = BIBLES[lang];
        Object.assign(manifest, { kind: "translation", id: b.id, title: b.title, abbreviation: b.short,
          translator: "The Church of Jesus Christ of Latter-day Saints", language: lang, versification: "native",
          copyright: "Text, chapter summaries and footnotes as published by The Church of Jesus Christ of Latter-day Saints, © Intellectual Reserve, Inc. Personal use only." });
      } else if (!english) {
        const title = workTitle(work[0], list);
        Object.assign(manifest, { role: "translation", id: `lds-${work[0]}-${lang}`, title, abbreviation: LANGS[lang],
          translator: "The Church of Jesus Christ of Latter-day Saints", language: lang });
      }
      manifest.books = list.map((b) => {
        // (the Spanish Psalms are named from a chapter's title, "Salmo 1": the book is "Salmos")
        const name = english ? b.info.b[2] : b.code === "PSA" && b.name === "Salmo" ? "Salmos" : b.name || b.info.b[2];
        return { code: b.code, name, title: english ? { pre: b.info.b[3][0], mid: null, main: b.info.b[3][1] } : { pre: null, mid: null, main: b.main || name },
          byline: b.byline, chapter_label: LABEL[b.code] || "Chapter" };
      });
      const r = { manifest, books: list.map((b) => ({ code: b.code, records: b.records })), notes };
      r.report = { books: list.length, verses: list.reduce((s, b) => s + b.verses, 0), notes: notes.length };
      out.push(r);
    }
    return out;
  }

  // inputs: one or more EPUBs (ArrayBuffer / Uint8Array). A book in two of them is taken from the one
  // with footnotes.
  async function convert(inputs) {
    if (!Array.isArray(inputs)) inputs = [inputs];
    const report = { files: [], books: 0, chapters: 0, verses: 0, notes: 0, warnings: [], leftOut: [] };
    const warn = (s) => { if (report.warnings.length < 200 && !report.warnings.includes(s)) report.warnings.push(s); };
    const books = new Map();
    const read = [];
    for (const buf of inputs) {
      const zip = readZip(buf), epub = await readEpub(zip);
      const lang = langOf(epub.language) || "en";
      if (!LANGS[lang]) throw new Error(`“${epub.title || "This EPUB"}” is in ${langName(lang)}, which can’t be added yet.`);
      const first = epub.spine.length ? await zip.text(epub.spine.find((p) => /\.x?html$/.test(p)) || epub.spine[0]) : "";
      const some = await Promise.all(epub.spine.slice(0, 40).map((p) => zip.text(p)));
      let kind;
      if (some.some((s) => /data-uri="\/scriptures\//.test(s))) kind = "2013";
      else if (lang !== "en" && some.some((s) => /role="doc-noteref"/.test(s))) kind = "print";
      else if (lang === "en" && epub.spine.some((p) => /06897_000_[\w-]+_\d{3}\.xhtml$/.test(p))) kind = "standard-works";
      else if (/lds_ePub_scriptures|studyNoteReference/.test(first + some.join(""))) {
        throw new Error(`“${epub.title}” is the Holy Bible EPUB. Use the Old Testament and New Testament EPUBs instead: they hold the same text and footnotes.`);
      } else throw new Error(`“${epub.title || "This EPUB"}” is not one of the scripture EPUBs from churchofjesuschrist.org.`);
      read.push({ zip, epub, kind, lang });
    }
    // the 2013 EPUBs first, so a book they hold is not taken from the Standard Works too
    read.sort((a, b) => (a.kind === "2013" ? 0 : 1) - (b.kind === "2013" ? 0 : 1));
    for (const { zip, epub, kind, lang } of read) {
      const mine = new Map();
      if (kind === "2013") await read2013(zip, epub, mine, report, warn, lang);
      else if (kind === "print") await readPrint(zip, epub, mine, report, warn, lang);
      else await readStandardWorks(zip, epub, mine, report, warn);
      let added = 0;
      for (const [code, b] of mine) if (!books.has(`${lang}.${code}`)) { books.set(`${lang}.${code}`, b); added++; }
      report.files.push({ title: epub.title, kind, books: added });
    }
    if (!books.size) throw new Error("No books of scripture were found in these EPUBs.");
    const packs = [...new Set(read.map((x) => x.lang))].flatMap((lang) => finish(books, report, warn, lang));
    if (!packs.length) throw new Error(report.warnings[report.warnings.length - 1] || "No packs could be made from these EPUBs.");
    for (const p of packs) p.report.problems = check(p);
    return { packs, report };
  }

  const jsonl = (rows) => rows.map((x) => JSON.stringify(x)).join("\n") + "\n";
  function files(r) {
    return [["manifest.json", JSON.stringify(r.manifest, null, 1)],
      ...r.books.map((b) => [`books/${b.code}.jsonl`, jsonl(b.records)]),
      ...(r.notes.length ? [["notes.jsonl", jsonl(r.notes)]] : [])];
  }
  const pack = (r) => writeZip(files(r));

  const api = { convert, pack, files };
  if (typeof module === "object" && module.exports) module.exports = api;
  else root.Lds2Biblepack = api;

  // ---------- command line ----------
  if (typeof require === "function" && typeof module === "object" && require.main === module) {
    const fs = require("fs"), path = require("path");
    const args = process.argv.slice(2), opt = (k) => { const i = args.indexOf(k); return i >= 0 ? args.splice(i, 2)[1] : null; };
    const dir = opt("-d") || ".", folder = args.includes("--folder") && args.splice(args.indexOf("--folder"), 1);
    if (!args.length) { console.error("usage: node lds2biblepack.js FILE.epub [FILE.epub …] [-d OUT_DIR] [--folder]"); process.exit(2); }
    (async () => {
      const r = await convert(args.map((a) => fs.readFileSync(a)));
      const rp = r.report;
      for (const f of rp.files) console.log(`${f.title} (${f.kind}): ${f.books} books`);
      console.log(`${rp.books} books, ${rp.chapters} chapters, ${rp.verses} verses, ${rp.notes} footnotes`);
      for (const s of rp.warnings) console.log("warning: " + s);
      let bad = 0;
      for (const p of r.packs) {
        for (const s of p.report.problems.slice(0, 50)) console.log(`problem (${p.manifest.id}): ${s}`);
        bad += p.report.problems.length;
        if (folder) {
          const d = path.join(dir, p.manifest.id);
          fs.rmSync(d, { recursive: true, force: true });
          for (const [name, text] of files(p)) { fs.mkdirSync(path.dirname(path.join(d, name)), { recursive: true }); fs.writeFileSync(path.join(d, name), text); }
          console.log("wrote " + d);
        } else {
          const dest = path.join(dir, p.manifest.id + ".scripturepack");
          fs.writeFileSync(dest, await pack(p));
          console.log(`wrote ${dest}: ${p.report.books} books, ${p.report.verses} verses, ${p.report.notes} footnotes`);
        }
      }
      process.exit(bad ? 1 : 0);
    })().catch((e) => { console.error(e.message); process.exit(1); });
  }
})(typeof self !== "undefined" ? self : this);
