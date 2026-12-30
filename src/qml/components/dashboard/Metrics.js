function bytes(value) {
  if (value == null) return "—";
  const units = ["B", "KB", "MB", "GB", "TB", "PB"];
  let i = 0;
  while (value >= 1024 && i < units.length - 1) {
    value /= 1024;
    ++i;
  }
  return value.toFixed(i && value < 100 ? 1 : 0) + " " + units[i];
}

function rate(value) {
  return value == null ? "—" : bytes(value) + "/s";
}

function percent(value) {
  return value == null ? "—" : value.toFixed(1) + "%";
}

function celsius(value) {
  return value == null ? "—" : Math.round(value) + "°C";
}

function total(a, b) {
  return a == null || b == null ? null : a + b;
}

// ponytail: summed RSS counts shared pages twice; use PSS if totals must be exact.
function merge(id, name, items) {
  const entry = {
    id,
    name,
    group: items[0].group,
    size: items.length,
    pid: Math.min(...items.map((p) => p.pid)),
  };
  for (const metric of ["cpu", "gpu", "ram", "read", "write"])
    entry[metric] = items.reduce(
      (sum, p) => (p[metric] == null ? sum : (sum ?? 0) + p[metric]),
      null,
    );
  return entry;
}

function grouped(
  processes,
  query,
  groups,
  collapsed,
  expanded,
  key,
  descending,
) {
  const term = query.trim().toLowerCase();
  const buckets = { apps: [], background: [], system: [] };
  for (const p of processes) {
    if (
      !term ||
      p.name.toLowerCase().includes(term) ||
      p.app?.toLowerCase().includes(term) ||
      String(p.pid).includes(term)
    )
      buckets[p.group].push(p);
  }
  const rows = [];
  let count = 0;
  for (const group of groups) {
    const items = buckets[group];
    if (!items.length) continue;
    count += items.length;
    rows.push({ group, count: items.length });
    if (collapsed.includes(group) && !term) continue;
    const compare = (a, b) => {
      if (a[key] == null || b[key] == null)
        return Number(a[key] == null) - Number(b[key] == null) || a.pid - b.pid;
      const diff =
        key === "name" ? a.name.localeCompare(b.name) : a[key] - b[key];
      return (descending ? -diff : diff) || a.pid - b.pid;
    };
    const apps = new Map();
    for (const item of items) {
      const name = item.app ?? item.name;
      if (!apps.has(name)) apps.set(name, []);
      apps.get(name).push(item);
    }
    const entries = Array.from(apps, ([name, members]) =>
      members.length > 1
        ? Object.assign(merge(group + "/" + name, name, members), { members })
        : members[0],
    );
    for (const entry of entries.sort(compare)) {
      rows.push(entry);
      if (entry.members && (term || expanded.includes(entry.id)))
        for (const item of entry.members.sort(compare))
          rows.push(Object.assign({ child: true }, item));
    }
  }
  return { rows, count };
}
