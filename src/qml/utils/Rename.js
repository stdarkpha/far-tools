// Alter's rule engine. Pure functions, tested by native/tests/rename.test.cjs.

var tabs = [
  ["all", "All"],
  ["pattern", "Pattern & Case"],
  ["trim", "Remove & Parts"],
  ["sequence", "Add, Date & Num"],
  ["filter", "Filters & Target"],
  ["special", "Special"],
];

var affix = ["None", "Prefix", "Suffix"];
function text(k, label, span, hint) {
  return {
    k: k,
    label: label,
    type: "text",
    value: "",
    span: span || 6,
    hint: hint || "",
  };
}
function num(k, label, span, value, min, max) {
  return {
    k: k,
    label: label,
    type: "num",
    value: value || 0,
    span: span || 2,
    min: min || 0,
    max: max === undefined ? 999999 : max,
  };
}
function opt(k, label, options, span, value) {
  return {
    k: k,
    label: label,
    type: "opt",
    options: options,
    value: value || options[0],
    span: span || 3,
  };
}
function check(k, label, span, value) {
  return { k: k, label: label, type: "check", value: !!value, span: span || 2 };
}

var schema = [
  {
    key: "regex",
    title: "RegEx",
    group: "pattern",
    fields: [
      text("match", "Match pattern"),
      text("replace", "Replace with", 6, "$1, $2…"),
      check("incExt", "Include ext", 3),
      check("simple", "Simple (* ?)", 3),
    ],
  },
  {
    key: "name",
    title: "File name",
    group: "pattern",
    fields: [
      opt("mode", "Base name mode", ["Keep", "Remove", "Fixed", "Reverse"], 6),
      text("fixed", "Fixed name"),
    ],
  },
  {
    key: "replace",
    title: "Replace",
    group: "pattern",
    fields: [
      text("match", "Find text"),
      text("with", "Replace with"),
      check("matchCase", "Match case", 3),
      check("first", "First only", 3),
    ],
  },
  {
    key: "case",
    title: "Case",
    group: "pattern",
    fields: [
      opt(
        "mode",
        "Transform case",
        ["Same", "Lower", "Upper", "Title", "Sentence"],
        6,
      ),
      text("except", "Exceptions", 6, "NASA:USB:PDF"),
    ],
  },
  {
    key: "remove",
    title: "Remove",
    group: "trim",
    fields: [
      num("firstN", "First n", 3),
      num("lastN", "Last n", 3),
      num("from", "From", 3),
      num("to", "To", 3),
      text("chars", "Chars", 3),
      text("words", "Words", 3, "Space separated"),
      opt("crop", "Crop", ["Before", "After"]),
      text("cropAt", "Crop at", 3),
      opt("leadDots", "Lead dots", ["None", ".", ".."], 6),
      check("digits", "Digits"),
      check("high", "High"),
      check("trim", "Trim"),
      check("ds", "D/S"),
      check("accents", "Accents"),
      check("sym", "Sym."),
    ],
  },
  {
    key: "moveParts",
    title: "Move / copy parts",
    group: "trim",
    fields: [
      opt("source", "Source", ["None", "Copy", "Move"]),
      opt("target", "Target", ["None", "To Start", "To End"]),
      num("from", "From", 2, 1, 1),
      num("to", "To (0 = end)"),
      text("sep", "Sep.", 2),
    ],
  },
  {
    key: "add",
    title: "Add",
    group: "sequence",
    fields: [
      text("prefix", "Prefix"),
      text("insert", "Insert", 4),
      num("at", "At"),
      text("suffix", "Suffix"),
      check("wordSpace", "Word space", 6),
    ],
  },
  {
    key: "autoDate",
    title: "Auto date",
    group: "sequence",
    fields: [
      opt("mode", "Mode", affix),
      opt("type", "Type", ["Created", "Modified", "Accessed", "Current"]),
      opt("fmt", "Format", ["DMY", "MDY", "YMD"], 2),
      text("sep", "Sep.", 2),
      text("seg", "Seg.", 2),
      text("custom", "Custom format", 4, "%Y-%m-%d"),
      num("off", "Offset days", 2, 0, -99999),
      check("cent", "4-digit year", 6),
    ],
  },
  {
    key: "appendFolder",
    title: "Append folder name",
    group: "sequence",
    fields: [
      opt("mode", "Name position", affix, 6),
      text("sep", "Separator", 4),
      num("levels", "Levels", 2, 1, 1, 10),
    ],
  },
  {
    key: "numbering",
    title: "Numbering",
    group: "sequence",
    fields: [
      opt("mode", "Mode", ["None", "Prefix", "Suffix", "Insert"], 4),
      num("at", "At"),
      num("start", "Start", 2, 1),
      num("incr", "Incr.", 2, 1, 1),
      num("pad", "Pad", 2, 0, 0, 12),
      text("sep", "Separator", 4),
      num("break", "Break"),
      opt("type", "Type", ["Decimal", "Hex", "Roman"]),
      opt("case", "Case", ["Same", "Upper", "Lower"]),
      check("folder", "Reset per folder", 6),
    ],
  },
  {
    key: "extension",
    title: "Extension",
    group: "pattern",
    fields: [
      opt(
        "mode",
        "Extension mode",
        ["Same", "Lower", "Upper", "Title", "Fixed", "Remove"],
        6,
      ),
      text("fixed", "Fixed extension"),
    ],
  },
  {
    key: "filters",
    title: "Selection filters",
    group: "filter",
    fields: [
      text("mask", "Mask", 4, "*.jpg;*.png"),
      num("lvl", "Depth (0 = all)"),
      num("nameMin", "Name min", 3),
      num("nameMax", "Name max", 3),
      num("pathMin", "Path min", 3),
      num("pathMax", "Path max", 3),
      text("condition", "Condition (JS)", 6, "size > 1000 && ext === 'jpg'"),
      check("hidden", "Hidden", 3),
      check("subfolders", "Subfolders", 3),
      check("matchCase", "Match case", 3),
      check("regEx", "RegEx mask", 3),
    ],
  },
  {
    key: "copyMove",
    title: "Copy / move to",
    group: "filter",
    fields: [
      {
        k: "path",
        label: "Destination folder",
        type: "dir",
        value: "",
        span: 6,
      },
      check("copyNotMove", "Copy, not move", 3, true),
      check("keepStr", "Keep structure", 3),
      num("segmentFrom", "Segment from", 3),
      num("segmentTo", "Segment to", 3),
    ],
  },
  {
    key: "special",
    title: "Special",
    group: "special",
    fields: [
      text("order", "Rule order", 6, "4,3,10"),
      text("translate", "Character translations", 6, "_= ,&=and"),
      text(
        "javascript",
        "JavaScript name",
        6,
        "name.replace(/x/g, '') + '.' + ext",
      ),
    ],
  },
];

function defaults() {
  var rules = {};
  schema.forEach(function (rule) {
    var r = (rules[rule.key] = { enabled: false });
    rule.fields.forEach(function (f) {
      r[f.k] = f.value;
    });
  });
  return rules;
}

function escape(s) {
  return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}
function split(name) {
  var dot = name.lastIndexOf(".");
  return dot > 0 ? [name.slice(0, dot), name.slice(dot + 1)] : [name, ""];
}
function join(base, ext) {
  return ext ? base + "." + ext : base;
}
function capital(s) {
  return s.charAt(0).toUpperCase() + s.slice(1).toLowerCase();
}
function insert(s, at, piece) {
  return s.slice(0, at) + piece + s.slice(at);
}
function attach(mode, base, piece, sep) {
  return mode === "Prefix"
    ? piece + sep + base
    : mode === "Suffix"
      ? base + sep + piece
      : base;
}
function folders(url) {
  return url
    .slice("file://".length)
    .split("/")
    .slice(0, -1)
    .filter(Boolean)
    .filter(function (part, i) {
      return i || !/^[a-z]:$/i.test(part); // Windows drive is not a folder
    })
    .map(function (part) {
      try {
        return decodeURIComponent(part);
      } catch (e) {
        return part;
      }
    });
}

function date(r, file, now) {
  var time = {
    Created: file.created,
    Modified: file.mtime,
    Accessed: file.accessed,
    Current: now,
  }[r.type];
  if (!time) return "";
  var d = new Date(time + r.off * 86400000);
  function two(n) {
    return (n < 10 ? "0" : "") + n;
  }
  var p = {
    Y: String(d.getFullYear()),
    y: two(d.getFullYear() % 100),
    m: two(d.getMonth() + 1),
    d: two(d.getDate()),
    H: two(d.getHours()),
    M: two(d.getMinutes()),
    S: two(d.getSeconds()),
  };
  if (r.custom)
    return r.custom.replace(/%([YymdHMS])/g, function (_, k) {
      return p[k];
    });
  return r.fmt
    .split("")
    .map(function (k) {
      return k === "Y" ? (r.cent ? p.Y : p.y) : p[k === "M" ? "m" : "d"];
    })
    .join(r.sep);
}

function number(r, index) {
  var n = r.start + (r["break"] ? index % r["break"] : index) * r.incr;
  var s = String(n);
  if (r.type === "Hex") s = n.toString(16).toUpperCase();
  else if (r.type === "Roman" && n > 0 && n < 4000) {
    s = "";
    var values = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
    var marks = [
      "M",
      "CM",
      "D",
      "CD",
      "C",
      "XC",
      "L",
      "XL",
      "X",
      "IX",
      "V",
      "IV",
      "I",
    ];
    for (var i = 0; i < values.length; ++i)
      while (n >= values[i]) {
        n -= values[i];
        s += marks[i];
      }
  }
  while (s.length < r.pad) s = "0" + s;
  return r["case"] === "Upper"
    ? s.toUpperCase()
    : r["case"] === "Lower"
      ? s.toLowerCase()
      : s;
}

var steps = {
  regex: function (s, r) {
    if (!r.match) return;
    var pattern = r.simple
      ? "^" +
        escape(r.match).replace(/\\\*/g, "(.*)").replace(/\\\?/g, "(.)") +
        "$"
      : r.match;
    var full = r.incExt ? join(s.base, s.ext) : s.base;
    var out = full.replace(
      new RegExp(pattern, r.simple ? "" : "g"),
      r.replace.replace(/\\(\d)/g, "$$$1"),
    );
    if (r.incExt) {
      var parts = split(out);
      s.base = parts[0];
      s.ext = parts[1];
    } else s.base = out;
  },
  name: function (s, r) {
    if (r.mode === "Remove") s.base = "";
    else if (r.mode === "Fixed") s.base = r.fixed;
    else if (r.mode === "Reverse")
      s.base = Array.from(s.base).reverse().join("");
  },
  replace: function (s, r) {
    if (!r.match) return;
    s.base = s.base.replace(
      new RegExp(
        escape(r.match),
        (r.first ? "" : "g") + (r.matchCase ? "" : "i"),
      ),
      function () {
        return r["with"];
      },
    );
  },
  case: function (s, r) {
    if (r.mode === "Lower") s.base = s.base.toLowerCase();
    else if (r.mode === "Upper") s.base = s.base.toUpperCase();
    else if (r.mode === "Title") s.base = s.base.replace(/[^\s_-]+/g, capital);
    else if (r.mode === "Sentence") s.base = capital(s.base);
    if (r.mode !== "Same")
      r.except
        .split(":")
        .filter(Boolean)
        .forEach(function (word) {
          s.base = s.base.replace(new RegExp(escape(word), "gi"), function () {
            return word;
          });
        });
  },
  remove: function (s, r) {
    var b = s.base;
    if (r.firstN) b = b.slice(r.firstN);
    if (r.lastN) b = b.slice(0, Math.max(0, b.length - r.lastN));
    if (r.from && r.to >= r.from) b = b.slice(0, r.from - 1) + b.slice(r.to);
    if (r.cropAt) {
      var at = b.indexOf(r.cropAt);
      if (at >= 0)
        b =
          r.crop === "Before" ? b.slice(at) : b.slice(0, at + r.cropAt.length);
    }
    r.chars.split("").forEach(function (c) {
      b = b.split(c).join("");
    });
    r.words
      .split(" ")
      .filter(Boolean)
      .forEach(function (w) {
        b = b.split(w).join("");
      });
    if (r.leadDots !== "None" && b.indexOf(r.leadDots) === 0)
      b = b.slice(r.leadDots.length);
    if (r.digits) b = b.replace(/[0-9]/g, "");
    if (r.accents)
      b = b
        .normalize("NFD")
        .replace(/[\u0300-\u036f]/g, "")
        .normalize("NFC");
    if (r.high) b = b.replace(/[^\x00-\x7f]/g, "");
    // ponytail: ASCII punctuation only; QML's RegExp has no \p{P}.
    if (r.sym) b = b.replace(/[!-\/:-@\[-`{-~]/g, "");
    if (r.ds) b = b.replace(/ {2,}/g, " ");
    if (r.trim) b = b.trim();
    s.base = b;
  },
  moveParts: function (s, r) {
    if (r.source === "None" || r.target === "None") return;
    var end = r.to || s.base.length;
    var part = s.base.slice(r.from - 1, end);
    if (!part) return;
    var rest =
      r.source === "Move"
        ? s.base.slice(0, r.from - 1) + s.base.slice(end)
        : s.base;
    s.base =
      r.target === "To Start" ? part + r.sep + rest : rest + r.sep + part;
  },
  add: function (s, r) {
    var b = r.insert ? insert(s.base, r.at, r.insert) : s.base;
    b = r.prefix + b + r.suffix;
    s.base = r.wordSpace ? b.replace(/([a-z0-9])(?=[A-Z])/g, "$1 ") : b;
  },
  autoDate: function (s, r, file, ctx) {
    var stamp = date(r, file, ctx.now);
    if (stamp) s.base = attach(r.mode, s.base, stamp, r.seg);
  },
  appendFolder: function (s, r, file) {
    var names = folders(file.url).slice(-r.levels).join(r.sep);
    if (names) s.base = attach(r.mode, s.base, names, r.sep);
  },
  numbering: function (s, r, file, ctx) {
    if (r.mode === "None") return;
    var key = r.folder ? folders(file.url).join("/") : "";
    var index = ctx.counts[key] || 0;
    ctx.counts[key] = index + 1;
    var n = number(r, index);
    s.base =
      r.mode === "Insert"
        ? insert(s.base, r.at, n)
        : attach(r.mode, s.base, n, r.sep);
  },
  extension: function (s, r) {
    if (r.mode === "Lower") s.ext = s.ext.toLowerCase();
    else if (r.mode === "Upper") s.ext = s.ext.toUpperCase();
    else if (r.mode === "Title") s.ext = capital(s.ext);
    else if (r.mode === "Remove") s.ext = "";
    else if (r.mode === "Fixed" && r.fixed) s.ext = r.fixed.replace(/^\./, "");
  },
};

// New names for `files`, in order. Throws on an invalid pattern or expression.
function names(files, rules, now) {
  var keys = Object.keys(steps);
  var special = rules.special;
  if (special.enabled && special.order) {
    var first = special.order
      .split(",")
      .map(function (n) {
        return keys[Number(n) - 1];
      })
      .filter(Boolean);
    keys = first.concat(
      keys.filter(function (k) {
        return first.indexOf(k) < 0;
      }),
    );
  }
  // The user's own expression, typed into their own app.
  var script =
    special.enabled && special.javascript
      ? new Function(
          "name",
          "ext",
          "size",
          "index",
          "return (" + special.javascript + ")",
        )
      : null;
  var pairs = special.enabled
    ? special.translate
        .split(",")
        .map(function (p) {
          var at = p.indexOf("=");
          return at > 0 ? [p.slice(0, at), p.slice(at + 1)] : null;
        })
        .filter(Boolean)
    : [];
  var ctx = { now: now, counts: {} };
  return files.map(function (file, index) {
    var parts = split(file.name);
    var s = { base: parts[0], ext: parts[1] };
    keys.forEach(function (key) {
      if (rules[key].enabled) steps[key](s, rules[key], file, ctx);
    });
    pairs.forEach(function (p) {
      s.base = s.base.split(p[0]).join(p[1]);
    });
    return script
      ? String(script(s.base, s.ext, file.size, index))
      : join(s.base, s.ext);
  });
}

function valid(name) {
  return (
    !!name && name !== "." && name !== ".." && !/[\/\\\u0000\ufffd]/.test(name)
  );
}

// Which scanned files are listed. `root` is the scanned folder URL.
function visible(files, f, root) {
  var depth = folders(root + "/x").length;
  var on = f.enabled;
  var masks =
    on && f.mask && f.mask !== "*"
      ? f.regEx
        ? [f.mask]
        : f.mask
            .split(";")
            .filter(Boolean)
            .map(function (m) {
              return (
                "^" +
                escape(m).replace(/\\\*/g, ".*").replace(/\\\?/g, ".") +
                "$"
              );
            })
      : [];
  masks = masks.map(function (m) {
    return new RegExp(m, f.matchCase ? "" : "i");
  });
  var test =
    on && f.condition
      ? new Function("name", "ext", "size", "return (" + f.condition + ")")
      : null;
  return files.filter(function (file) {
    var dirs = folders(file.url);
    var below = dirs.slice(depth);
    if (
      !(on && f.hidden) &&
      (file.hidden ||
        below.concat(file.name).some(function (p) {
          return p.charAt(0) === ".";
        }))
    )
      return false;
    if (!on) return true;
    var path = "/" + dirs.concat(file.name).join("/");
    return (
      (!f.lvl || below.length <= f.lvl) &&
      (!masks.length ||
        masks.some(function (m) {
          return m.test(file.name);
        })) &&
      file.name.length >= f.nameMin &&
      (!f.nameMax || file.name.length <= f.nameMax) &&
      path.length >= f.pathMin &&
      (!f.pathMax || path.length <= f.pathMax) &&
      (!test || !!test(split(file.name)[0], file.ext, file.size))
    );
  });
}

// What would change for the selected files: { changes: {url: {name, dirs, conflict}}, count, conflicts, copy, target }.
function plan(files, selected, all, rules, root, now) {
  if (rules.copyMove.enabled && !rules.copyMove.path)
    throw new Error("Choose a destination folder for Copy / move to");
  var chosen = files.filter(function (f) {
    return selected.has(f.url);
  });
  var out = names(chosen, rules, now);
  var cm = rules.copyMove;
  var target = cm.enabled ? cm.path : "";
  var depth = folders(root + "/x").length;
  var changes = {},
    taken = new Map(),
    moving = new Set(),
    count = 0,
    conflicts = 0;
  chosen.forEach(function (file, i) {
    var from = folders(file.url);
    var dirs = [];
    if (target && cm.segmentFrom)
      dirs = from.slice(cm.segmentFrom - 1, cm.segmentTo || from.length);
    else if (target && cm.keepStr) dirs = from.slice(depth);
    if (!target && out[i] === file.name) return;
    var key = (target || from.join("/")) + "/" + dirs.concat(out[i]).join("/");
    changes[file.url] = {
      name: out[i],
      dirs: dirs,
      conflict: !valid(out[i]),
      key: key,
    };
    if (taken.has(key))
      changes[taken.get(key)].conflict = changes[file.url].conflict = true;
    taken.set(key, file.url);
    if (!(target && cm.copyNotMove)) moving.add(file.url);
  });
  // A name held by a file that stays put is a conflict too.
  all.forEach(function (file) {
    var url =
      !moving.has(file.url) &&
      taken.get(folders(file.url).join("/") + "/" + file.name);
    if (url && !target) changes[url].conflict = true;
  });
  Object.keys(changes).forEach(function (url) {
    ++count;
    if (changes[url].conflict) ++conflicts;
  });
  return {
    changes: changes,
    count: count,
    conflicts: conflicts,
    target: target,
    copy: !!target && cm.copyNotMove,
  };
}
