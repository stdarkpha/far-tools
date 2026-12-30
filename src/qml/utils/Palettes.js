// Settings palette data and token grouping. Check: node tests/palettes.test.cjs
// Preset hexes are data shown to the user, not UI styling.

// Matugen token to the Theme.qml property it drives.
var roles = {
  primary: "primary",
  on_primary: "primaryText",
  primary_container: "primaryContainer",
  on_primary_container: "primaryContainerText",
  secondary: "secondary",
  secondary_container: "secondaryContainer",
  on_secondary_container: "secondaryContainerText",
  tertiary: "tertiary",
  surface: "surface",
  surface_container_low: "surfaceContainerLow",
  surface_container: "surfaceContainer",
  surface_container_high: "surfaceContainerHigh",
  on_surface: "surfaceText",
  on_surface_variant: "surfaceVariantText",
  outline: "outline",
  outline_variant: "outlineVariant",
  error: "error",
};

// Imported theme file (trust boundary): flat { snake_case: "#rrggbb" }.
// Returns { tokens } or { error }.
function parseTheme(text) {
  let raw;
  try {
    raw = JSON.parse(text);
  } catch (e) {
    return { error: "Not a valid JSON file." };
  }
  if (!raw || typeof raw !== "object" || Array.isArray(raw))
    return { error: "Expected an object of color tokens." };
  const tokens = {};
  for (const key in raw) {
    if (!/^[a-z0-9_]{1,64}$/.test(key))
      return { error: "Token names must be snake_case." };
    if (!/^#[0-9a-fA-F]{6}$/.test(String(raw[key])))
      return { error: key + " is not a #rrggbb color." };
    tokens[key] = raw[key];
  }
  return tokens.surface ? { tokens } : { error: "Missing the surface token." };
}

// Readable text on a "#rrggbb" (or Qt "#aarrggbb") swatch.
function contrast(hex) {
  const n = parseInt(hex.slice(-6), 16);
  const luminance =
    (0.299 * (n >> 16) + 0.587 * ((n >> 8) & 255) + 0.114 * (n & 255)) / 255;
  return luminance > 0.58 ? "#000000" : "#ffffff";
}

// Non-empty sections of matching tokens. Flat mode is one untitled section.
function sections(tokens, query, grouped) {
  const q = query.trim().toLowerCase();
  const pick = (keys) =>
    keys
      .filter(
        (k) => tokens[k] && (k + " " + tokens[k]).toLowerCase().includes(q),
      )
      .map((name) => ({ name, hex: tokens[name], role: roles[name] ?? "" }));
  const keys = Object.keys(tokens);
  // Qt's JS engine has no flatMap.
  const known = [].concat(...groups.map((g) => g.keys));
  const all = grouped
    ? groups
        .map((g) => ({
          title: g.title,
          description: g.description,
          items: pick(g.keys),
        }))
        .concat({
          title: "Other / Extra Tokens",
          description:
            "Additional desktop or GTK-specific variables found in this color scheme.",
          items: pick(keys.filter((k) => !known.includes(k))),
        })
    : [{ title: "", description: "", items: pick(keys) }];
  return all.filter((s) => s.items.length);
}

var groups = [
  {
    id: "primary",
    title: "Primary & Accent",
    description:
      "Main brand action color, active buttons, links, highlights, and key containers.",
    keys: [
      "primary",
      "on_primary",
      "primary_container",
      "on_primary_container",
      "inverse_primary",
      "surface_tint",
      "source_color",
    ],
  },
  {
    id: "secondary",
    title: "Secondary",
    description:
      "Less prominent components such as filter chips, secondary badges, and gradient pairs.",
    keys: [
      "secondary",
      "on_secondary",
      "secondary_container",
      "on_secondary_container",
    ],
  },
  {
    id: "tertiary",
    title: "Tertiary",
    description:
      "Contrasting accent used to balance primary/secondary or highlight special states.",
    keys: [
      "tertiary",
      "on_tertiary",
      "tertiary_container",
      "on_tertiary_container",
    ],
  },
  {
    id: "surface",
    title: "Surface Hierarchy",
    description:
      "Layered backgrounds ordered from lowest base canvas to highest floating panels.",
    keys: [
      "surface_container_lowest",
      "surface_container_low",
      "surface",
      "surface_dim",
      "surface_container",
      "surface_container_high",
      "surface_container_highest",
      "surface_bright",
      "surface_variant",
    ],
  },
  {
    id: "text",
    title: "Typography & Inverse",
    description:
      "Foreground text colors paired with surfaces for contrast and inverted elements.",
    keys: [
      "on_surface",
      "on_surface_variant",
      "inverse_surface",
      "inverse_on_surface",
    ],
  },
  {
    id: "outline",
    title: "Outlines & Overlays",
    description: "Dividers, borders, modal scrims, and drop shadows.",
    keys: ["outline", "outline_variant", "scrim", "shadow"],
  },
  {
    id: "error",
    title: "Semantic / Error",
    description: "Destructive actions, validation alerts, and error banners.",
    keys: ["error", "on_error", "error_container", "on_error_container"],
  },
];

// Feature accents, from assets/logo/<id>.svg except neat and hunt (chosen
// colours differ from their SVGs). Other pages use `main`.
var accents = {
  main: "#050afc",
  neat: "#12a7ff",
  sync: "#8167ff",
  hunt: "#fe7701",
  alter: "#82eb36",
  space: "#ff0094",
  dice: "#e8c316",
  swap: "#e44438",
};

// Color picker field. Formats: 0 hex, 1 "r, g, b", 2 "h, s%, l%".
function formatColor(hex, format) {
  if (format === 0) return hex.toUpperCase();
  const [r, g, b] = channels(hex);
  if (format === 1)
    return [r, g, b].map((v) => Math.round(v * 255)).join(", ");
  const max = Math.max(r, g, b);
  const d = max - Math.min(r, g, b);
  const l = max - d / 2;
  const h = !d
    ? 0
    : max === r
      ? (g - b) / d
      : max === g
        ? (b - r) / d + 2
        : (r - g) / d + 4;
  return [
    Math.round(h * 60 + 360) % 360,
    Math.round(d ? (d / (1 - Math.abs(2 * l - 1))) * 100 : 0) + "%",
    Math.round(l * 100) + "%",
  ].join(", ");
}

// Typed text back to "#rrggbb", or "" while it is not a color.
function parseColor(text, format) {
  const t = text.trim();
  if (format === 0)
    return /^#?[0-9a-f]{6}$/i.test(t) ? "#" + t.slice(-6).toLowerCase() : "";
  const m = /^(\d{1,3})[\s,]+(\d{1,3})(%?)[\s,]+(\d{1,3})(%?)$/.exec(t);
  if (!m) return "";
  const [x, y, z] = [m[1], m[2], m[4]].map(Number);
  if (format === 1)
    return !m[3] && !m[5] && Math.max(x, y, z) <= 255
      ? toHex([x / 255, y / 255, z / 255])
      : "";
  if (x > 360 || y > 100 || z > 100) return "";
  const l = z / 100;
  const a = (y / 100) * Math.min(l, 1 - l);
  return toHex(
    [0, 8, 4].map((n) => {
      const k = (n + x / 30) % 12;
      return l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1));
    }),
  );
}

function channels(hex) {
  return [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
}

function toHex(rgb) {
  return (
    "#" +
    rgb
      .map((v) =>
        Math.round(v * 255)
          .toString(16)
          .padStart(2, "0"),
      )
      .join("")
  );
}

function mix(a, b, amount) {
  const to = channels(b);
  return toHex(channels(a).map((v, i) => v * amount + to[i] * (1 - amount)));
}

// WCAG contrast ratio, 1 to 21.
function ratio(a, b) {
  const [x, y] = [a, b].map((hex) => {
    const [r, g, bl] = channels(hex).map((v) =>
      v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4),
    );
    return 0.2126 * r + 0.7152 * g + 0.0722 * bl;
  });
  return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
}

// Same colour with hue turned (degrees) and saturation scaled.
function shift(hex, turn, saturation) {
  const [r, g, b] = channels(hex);
  const max = Math.max(r, g, b);
  const d = max - Math.min(r, g, b);
  const l = max - d / 2;
  const s = d ? Math.min(1, (d / (1 - Math.abs(2 * l - 1))) * saturation) : 0;
  const h = !d
    ? 0
    : max === r
      ? (g - b) / d
      : max === g
        ? (b - r) / d + 2
        : (r - g) / d + 4;
  const a = s * Math.min(l, 1 - l);
  return toHex(
    [0, 8, 4].map((n) => {
      const k = (n + h * 2 + turn / 30 + 24) % 12;
      return l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1));
    }),
  );
}

// Moves a colour toward white (dark) or black (light) until it reads on `bg`.
function legible(hex, bg, dark, min) {
  let out = hex;
  for (let i = 1; i <= 50 && ratio(out, bg) < min; i++)
    out = mix(dark ? "#ffffff" : "#000000", hex, i / 50);
  return out;
}

// Alter's lime turns muddy once darkened for light mode; saturate it first.
function vivid(accent) {
  return accent === accents.alter ? shift(accent, 0, 2) : accent;
}

// Light mode button fill: the accent, deepened only until white reads on it.
function lightFill(accent) {
  return legible(vivid(accent), "#ffffff", false, 3);
}

// Default colours plus one accent. Light: white cards on slate. Dark: OLED
// neutrals from app/assets/css/main.css.
function builtin(accent, dark) {
  const t = dark
    ? {
        surface: "#000000",
        surface_container_low: "#0a0a0a",
        surface_container: "#171717",
        surface_container_high: "#262626",
        on_surface: "#e5e5e5",
        on_surface_variant: "#a3a3a3",
        outline: "#737373",
        outline_variant: "#404040",
        error: "#f87171",
      }
    : {
        surface: "#f1f5f9",
        surface_container_low: "#f8fafc",
        surface_container: "#ffffff",
        surface_container_high: "#e2e8f0",
        on_surface: "#0f172a",
        on_surface_variant: "#475569",
        outline: "#64748b",
        outline_variant: "#cbd5e1",
        error: "#b91c1c",
      };
  const read = (hex) => legible(hex, dark ? t.surface_container : t.surface, dark, 4.5);
  t.primary = read(dark ? accent : vivid(accent));
  t.secondary = read(shift(accent, 0, 0.4));
  t.tertiary = read(shift(accent, 60, 0.8));
  // Light fills (lightFill) are deep enough for white labels.
  t.on_primary =
    !dark || ratio(t.primary, "#ffffff") >= ratio(t.primary, "#000000")
      ? "#ffffff"
      : "#000000";
  for (const [name, tint] of [
    ["primary_container", accent],
    ["secondary_container", t.secondary],
  ]) {
    t[name] = mix(tint, t.surface, dark ? 0.3 : 0.16);
    t["on_" + name] = legible(tint, t[name], dark, 7);
  }
  return t;
}

var presets = [
  {
    id: "catppuccin-mocha",
    name: "Catppuccin Mocha",
    description: "Soothing pastel lavender & deep slate",
    tokens: {
      source_color: "#cba6f7",
      primary: "#cba6f7",
      on_primary: "#11111b",
      primary_container: "#453564",
      on_primary_container: "#f2e8ff",
      inverse_primary: "#7449b8",
      surface_tint: "#cba6f7",
      secondary: "#89b4fa",
      on_secondary: "#11111b",
      secondary_container: "#2b3b5c",
      on_secondary_container: "#dce9ff",
      tertiary: "#f5c2e7",
      on_tertiary: "#1e1e2e",
      tertiary_container: "#57364f",
      on_tertiary_container: "#ffe4f6",
      surface_container_lowest: "#11111b",
      surface_container_low: "#181825",
      surface: "#1e1e2e",
      surface_dim: "#181825",
      surface_container: "#242538",
      surface_container_high: "#313244",
      surface_container_highest: "#3b3d52",
      surface_bright: "#45475a",
      surface_variant: "#313244",
      on_surface: "#cdd6f4",
      on_surface_variant: "#a6adc8",
      inverse_surface: "#cdd6f4",
      inverse_on_surface: "#1e1e2e",
      outline: "#6c7086",
      outline_variant: "#313244",
      scrim: "#000000",
      shadow: "#000000",
      error: "#f38ba8",
      on_error: "#11111b",
      error_container: "#5c2635",
      on_error_container: "#ffd9e2",
    },
  },
  {
    id: "tokyo-night",
    name: "Tokyo Night",
    description: "Neon indigo & midnight blue",
    tokens: {
      source_color: "#7aa2f7",
      primary: "#7aa2f7",
      on_primary: "#15161e",
      primary_container: "#283b66",
      on_primary_container: "#d8e4ff",
      inverse_primary: "#3d59a1",
      surface_tint: "#7aa2f7",
      secondary: "#7dcfff",
      on_secondary: "#15161e",
      secondary_container: "#1f4259",
      on_secondary_container: "#d2f1ff",
      tertiary: "#bb9af7",
      on_tertiary: "#15161e",
      tertiary_container: "#3f2e63",
      on_tertiary_container: "#ede0ff",
      surface_container_lowest: "#13141c",
      surface_container_low: "#16161e",
      surface: "#1a1b26",
      surface_dim: "#16161e",
      surface_container: "#1f2335",
      surface_container_high: "#292e42",
      surface_container_highest: "#343b58",
      surface_bright: "#414868",
      surface_variant: "#292e42",
      on_surface: "#c0caf5",
      on_surface_variant: "#9aa5ce",
      inverse_surface: "#c0caf5",
      inverse_on_surface: "#1a1b26",
      outline: "#565f89",
      outline_variant: "#292e42",
      scrim: "#000000",
      shadow: "#000000",
      error: "#f7768e",
      on_error: "#15161e",
      error_container: "#592331",
      on_error_container: "#ffd9df",
    },
  },
  {
    id: "nord",
    name: "Nord Frost",
    description: "Arctic cyan & polar night slate",
    tokens: {
      source_color: "#88c0d0",
      primary: "#88c0d0",
      on_primary: "#242933",
      primary_container: "#304d57",
      on_primary_container: "#d8f4fc",
      inverse_primary: "#4c7987",
      surface_tint: "#88c0d0",
      secondary: "#81a1c1",
      on_secondary: "#242933",
      secondary_container: "#35485c",
      on_secondary_container: "#d7e6f7",
      tertiary: "#b48ead",
      on_tertiary: "#242933",
      tertiary_container: "#4f3a4b",
      on_tertiary_container: "#f3deef",
      surface_container_lowest: "#242933",
      surface_container_low: "#292e39",
      surface: "#2e3440",
      surface_dim: "#292e39",
      surface_container: "#3b4252",
      surface_container_high: "#434c5e",
      surface_container_highest: "#4c566a",
      surface_bright: "#59647a",
      surface_variant: "#434c5e",
      on_surface: "#eceff4",
      on_surface_variant: "#d8dee9",
      inverse_surface: "#eceff4",
      inverse_on_surface: "#2e3440",
      outline: "#616e88",
      outline_variant: "#434c5e",
      scrim: "#000000",
      shadow: "#000000",
      error: "#bf616a",
      on_error: "#eceff4",
      error_container: "#542a2e",
      on_error_container: "#fadadd",
    },
  },
  {
    id: "gruvbox-dark",
    name: "Gruvbox Dark",
    description: "Retro warm amber & earthy charcoal",
    tokens: {
      source_color: "#fabd2f",
      primary: "#fabd2f",
      on_primary: "#1d2021",
      primary_container: "#5c4211",
      on_primary_container: "#ffe9b3",
      inverse_primary: "#b57614",
      surface_tint: "#fabd2f",
      secondary: "#fe8019",
      on_secondary: "#1d2021",
      secondary_container: "#5e320b",
      on_secondary_container: "#ffdcc2",
      tertiary: "#b8bb26",
      on_tertiary: "#1d2021",
      tertiary_container: "#43450f",
      on_tertiary_container: "#f0f2b6",
      surface_container_lowest: "#1d2021",
      surface_container_low: "#242424",
      surface: "#282828",
      surface_dim: "#1d2021",
      surface_container: "#32302f",
      surface_container_high: "#3c3836",
      surface_container_highest: "#504945",
      surface_bright: "#665c54",
      surface_variant: "#3c3836",
      on_surface: "#ebdbb2",
      on_surface_variant: "#d5c4a1",
      inverse_surface: "#ebdbb2",
      inverse_on_surface: "#282828",
      outline: "#7c6f64",
      outline_variant: "#3c3836",
      scrim: "#000000",
      shadow: "#000000",
      error: "#fb4934",
      on_error: "#1d2021",
      error_container: "#631a12",
      on_error_container: "#ffd5cf",
    },
  },
  {
    id: "rose-pine",
    name: "Rosé Pine",
    description: "Velvet iris, rose gold & deep plum",
    tokens: {
      source_color: "#c4a7e7",
      primary: "#c4a7e7",
      on_primary: "#191724",
      primary_container: "#443559",
      on_primary_container: "#f0e5ff",
      inverse_primary: "#7e5ea6",
      surface_tint: "#c4a7e7",
      secondary: "#ebbcba",
      on_secondary: "#191724",
      secondary_container: "#593b3c",
      on_secondary_container: "#ffe5e4",
      tertiary: "#9ccfd8",
      on_tertiary: "#191724",
      tertiary_container: "#2e4e54",
      on_tertiary_container: "#d9f6fb",
      surface_container_lowest: "#13111c",
      surface_container_low: "#16141f",
      surface: "#191724",
      surface_dim: "#16141f",
      surface_container: "#1f1d2e",
      surface_container_high: "#26233a",
      surface_container_highest: "#312d4a",
      surface_bright: "#403d52",
      surface_variant: "#26233a",
      on_surface: "#e0def4",
      on_surface_variant: "#908caa",
      inverse_surface: "#e0def4",
      inverse_on_surface: "#191724",
      outline: "#6e6a86",
      outline_variant: "#26233a",
      scrim: "#000000",
      shadow: "#000000",
      error: "#eb6f92",
      on_error: "#191724",
      error_container: "#5c2436",
      on_error_container: "#ffd8e3",
    },
  },
  {
    id: "everforest",
    name: "Everforest Dark",
    description: "Warm forest moss & soft sage",
    tokens: {
      source_color: "#a7c080",
      primary: "#a7c080",
      on_primary: "#1e2326",
      primary_container: "#3b4a2b",
      on_primary_container: "#e1f2c9",
      inverse_primary: "#5d7340",
      surface_tint: "#a7c080",
      secondary: "#83c092",
      on_secondary: "#1e2326",
      secondary_container: "#2d4b37",
      on_secondary_container: "#d4f5dd",
      tertiary: "#dbbc7f",
      on_tertiary: "#1e2326",
      tertiary_container: "#544425",
      on_tertiary_container: "#faf0d4",
      surface_container_lowest: "#1e2326",
      surface_container_low: "#232a2e",
      surface: "#272e33",
      surface_dim: "#232a2e",
      surface_container: "#2e383c",
      surface_container_high: "#374145",
      surface_container_highest: "#414b50",
      surface_bright: "#4f5b58",
      surface_variant: "#374145",
      on_surface: "#d3c6aa",
      on_surface_variant: "#9da9a0",
      inverse_surface: "#d3c6aa",
      inverse_on_surface: "#272e33",
      outline: "#7a8478",
      outline_variant: "#374145",
      scrim: "#000000",
      shadow: "#000000",
      error: "#e67e80",
      on_error: "#1e2326",
      error_container: "#59292b",
      on_error_container: "#ffd9da",
    },
  },
  {
    id: "cyber-oled",
    name: "OLED Cyan",
    description: "Pure pitch black with electric cyan",
    tokens: {
      source_color: "#22d3ee",
      primary: "#22d3ee",
      on_primary: "#001f24",
      primary_container: "#004e59",
      on_primary_container: "#b3f5ff",
      inverse_primary: "#0891b2",
      surface_tint: "#22d3ee",
      secondary: "#38bdf8",
      on_secondary: "#001e2b",
      secondary_container: "#074666",
      on_secondary_container: "#cbeeff",
      tertiary: "#818cf8",
      on_tertiary: "#12153d",
      tertiary_container: "#2f3573",
      on_tertiary_container: "#e0e3ff",
      surface_container_lowest: "#000000",
      surface_container_low: "#050709",
      surface: "#000000",
      surface_dim: "#000000",
      surface_container: "#0c1014",
      surface_container_high: "#161c22",
      surface_container_highest: "#222a33",
      surface_bright: "#2d3742",
      surface_variant: "#161c22",
      on_surface: "#f1f5f9",
      on_surface_variant: "#94a3b8",
      inverse_surface: "#f1f5f9",
      inverse_on_surface: "#000000",
      outline: "#475569",
      outline_variant: "#1e293b",
      scrim: "#000000",
      shadow: "#000000",
      error: "#fb7185",
      on_error: "#2b060d",
      error_container: "#631523",
      on_error_container: "#ffd9df",
    },
  },
  {
    id: "catppuccin-latte",
    name: "Catppuccin Latte",
    description: "Soft daylight with vivid mauve",
    tokens: {
      source_color: "#8839ef",
      primary: "#8839ef",
      on_primary: "#ffffff",
      primary_container: "#eadcfd",
      on_primary_container: "#3b1470",
      inverse_primary: "#cba6f7",
      surface_tint: "#8839ef",
      secondary: "#1e66f5",
      on_secondary: "#ffffff",
      secondary_container: "#d6e4fd",
      on_secondary_container: "#0b2f7a",
      tertiary: "#ea76cb",
      on_tertiary: "#4a1040",
      tertiary_container: "#fbdcf2",
      on_tertiary_container: "#6b1d55",
      surface_container_lowest: "#ffffff",
      surface_container_low: "#e6e9ef",
      surface: "#eff1f5",
      surface_dim: "#dce0e8",
      surface_container: "#ffffff",
      surface_container_high: "#dce0e8",
      surface_container_highest: "#ccd0da",
      surface_bright: "#ffffff",
      surface_variant: "#ccd0da",
      on_surface: "#4c4f69",
      on_surface_variant: "#5c5f77",
      inverse_surface: "#4c4f69",
      inverse_on_surface: "#eff1f5",
      outline: "#7c7f93",
      outline_variant: "#ccd0da",
      scrim: "#000000",
      shadow: "#000000",
      error: "#d20f39",
      on_error: "#ffffff",
      error_container: "#fbd5dc",
      on_error_container: "#6e0820",
    },
  },
  {
    id: "dracula",
    name: "Dracula",
    description: "Vampire purple, pink & graphite",
    tokens: {
      source_color: "#bd93f9",
      primary: "#bd93f9",
      on_primary: "#1e1f29",
      primary_container: "#4b3b73",
      on_primary_container: "#ecdfff",
      inverse_primary: "#7c4dcc",
      surface_tint: "#bd93f9",
      secondary: "#ff79c6",
      on_secondary: "#1e1f29",
      secondary_container: "#6b2f55",
      on_secondary_container: "#ffdcef",
      tertiary: "#8be9fd",
      on_tertiary: "#1e1f29",
      tertiary_container: "#1f5661",
      on_tertiary_container: "#d7f8ff",
      surface_container_lowest: "#1e1f29",
      surface_container_low: "#21222c",
      surface: "#282a36",
      surface_dim: "#21222c",
      surface_container: "#303241",
      surface_container_high: "#3a3c4e",
      surface_container_highest: "#44475a",
      surface_bright: "#525568",
      surface_variant: "#3a3c4e",
      on_surface: "#f8f8f2",
      on_surface_variant: "#bfc2d4",
      inverse_surface: "#f8f8f2",
      inverse_on_surface: "#282a36",
      outline: "#6272a4",
      outline_variant: "#44475a",
      scrim: "#000000",
      shadow: "#000000",
      error: "#ff5555",
      on_error: "#1e1f29",
      error_container: "#6e2222",
      on_error_container: "#ffdada",
    },
  },
];
