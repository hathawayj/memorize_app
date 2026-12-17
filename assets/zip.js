/* Minimal ZIP reader for .scripturepack files (stored or deflated entries; no ZIP64).
   readZip(ArrayBuffer) -> { names, has(name), text(name) -> Promise<string> }
   openZip(size, read) -> Promise of the same, for a file that stays on disk: read(from, len) gives
   part of it (a Promise of a Uint8Array). Only its directory is read at once, each entry when asked. */
(function (root) {
  async function inflateRaw(u8) {
    const stream = new Blob([u8]).stream().pipeThrough(new DecompressionStream("deflate-raw"));
    return new Uint8Array(await new Response(stream).arrayBuffer());
  }
  const dec = new TextDecoder("utf-8");
  const view = (u8) => new DataView(u8.buffer, u8.byteOffset, u8.byteLength);
  const NOT_ZIP = "not a zip / .biblepack file";
  // where the directory is, from the file's last bytes; null when they don't reach its end record
  function findEnd(tail) {
    const dv = view(tail);
    for (let i = tail.length - 22; i >= Math.max(0, tail.length - 65557); i--) {
      if (dv.getUint32(i, true) === 0x06054b50) return { count: dv.getUint16(i + 10, true), size: dv.getUint32(i + 12, true), at: dv.getUint32(i + 16, true) };
    }
    return null;
  }
  function readDirectory(u8, count) {
    const dv = view(u8), entries = {};
    let p = 0;
    for (let k = 0; k < count; k++) {
      if (dv.getUint32(p, true) !== 0x02014b50) throw new Error("damaged zip directory");
      const method = dv.getUint16(p + 10, true);
      const csize = dv.getUint32(p + 20, true);
      const nlen = dv.getUint16(p + 28, true), xlen = dv.getUint16(p + 30, true), clen = dv.getUint16(p + 32, true);
      const lho = dv.getUint32(p + 42, true);
      const name = dec.decode(u8.subarray(p + 46, p + 46 + nlen));
      entries[name] = { method, csize, lho };
      p += 46 + nlen + xlen + clen;
    }
    return entries;
  }
  // an entry's packed bytes, from bytes that start at its own header; { need } when they stop short
  function packed(u8, n, en) {
    const dv = view(u8);
    if (dv.getUint32(0, true) !== 0x04034b50) throw new Error("damaged zip entry " + n);
    const start = 30 + dv.getUint16(26, true) + dv.getUint16(28, true), need = start + en.csize;
    return need <= u8.length ? { raw: u8.subarray(start, need) } : { need };
  }
  function zipOf(entries, bytesOf) {
    return {
      names: Object.keys(entries),
      has: (n) => Object.prototype.hasOwnProperty.call(entries, n),
      async text(n) {
        const en = entries[n];
        if (!en) throw new Error("missing " + n);
        const { raw } = await bytesOf(n, en);
        if (!raw) throw new Error("damaged zip entry " + n);
        let out;
        if (en.method === 0) out = raw;
        else if (en.method === 8) out = await inflateRaw(raw);
        else throw new Error("unsupported compression in " + n);
        return dec.decode(out);
      },
    };
  }
  function readZip(buf) {
    const u8 = new Uint8Array(buf), end = findEnd(u8);
    if (!end) throw new Error(NOT_ZIP);
    return zipOf(readDirectory(u8.subarray(end.at), end.count), async (n, en) => packed(u8.subarray(en.lho), n, en));
  }
  async function openZip(size, read) {
    if (size <= 98304) { const all = await read(0, size); return readZip(all.slice().buffer); }   // (small: one read)
    let from = size - 16384, tail = await read(from, size - from), end = findEnd(tail);
    if (!end) { from = size - 65557; tail = await read(from, size - from); end = findEnd(tail); }   // (a long zip comment)
    if (!end) throw new Error(NOT_ZIP);
    const dir = end.at >= from ? tail.subarray(end.at - from) : await read(end.at, end.size);
    return zipOf(readDirectory(dir, end.count), async (n, en) => {
      // (the header's own length isn't in the directory: allow for it, and ask again if that was short)
      let got = packed(await read(en.lho, Math.min(size - en.lho, 30 + 1024 + en.csize)), n, en);
      if (got.need) got = packed(await read(en.lho, got.need), n, en);
      return got;
    });
  }
  root.readZip = readZip;
  root.openZip = openZip;
})(typeof window !== "undefined" ? window : globalThis);
