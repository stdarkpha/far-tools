// Feature IDs also identify the corresponding assets/logo SVGs.
function features(selection, targets) {
  if (selection.kind === "empty")
    return ["neat", "sync", "hunt", "alter", "space", "dice", "swap"];
  if (selection.kind === "folders")
    return selection.count === 1
      ? ["neat", "hunt", "alter", "space", "dice"]
      : ["neat", "sync", "hunt", "dice"];
  if (selection.kind !== "files" && selection.kind !== "mixed") return [];
  if (selection.count === 1) return targets;
  const ids = ["neat", "hunt", "alter", "space", "dice"];
  if (targets.length) ids.push("swap");
  return ids;
}

function wrap(index, count) {
  return count ? ((index % count) + count) % count : 0;
}

// Angles are clockwise from twelve o'clock, with the dial rotation removed.
function sectorAt(x, y, rotation, count, inner, outer, gap) {
  const radius = Math.hypot(x, y);
  if (!count || radius < inner || radius > outer) return -1;
  const step = (2 * Math.PI) / count;
  const angle = Math.atan2(x, -y) - (rotation * Math.PI) / 180;
  const nearest = Math.round(angle / step);
  const edge = radius * Math.sin(step / 2 - Math.abs(angle - nearest * step));
  return count > 1 && edge < gap / 2 ? -1 : wrap(nearest, count);
}

function menuSide(index, turns, count) {
  return ["top", "right", "bottom", "left"][
    wrap(Math.round(((index + turns) * 4) / Math.max(1, count)), 4)
  ];
}

// Prefer the selected edge. When it is flush with the monitor, use the
// adjacent edge with more room instead of displacing the wheel from the cursor.
function fitSide(side, cx, cy, width, height) {
  const free = { top: cy, bottom: height - cy, left: cx, right: width - cx };
  const vertical = side === "top" || side === "bottom";
  if (free[side] >= (vertical ? 260 : 456)) return side;
  const lateral = free.left > free.right ? "left" : "right";
  const row = free.top > free.bottom ? "top" : "bottom";
  if (vertical) return free[lateral] >= 456 ? lateral : row;
  return free[row] >= 260 ? row : lateral;
}

// React to the first partial tick immediately. Accumulate smooth movement only
// within the same gesture and direction, so reversing never loses a notch.
function scroll(angle, pixels, previous) {
  const delta = angle / 120 || pixels / 48;
  if (!delta) return null;
  const direction = Math.sign(delta);
  const amount =
    previous && previous.direction === direction
      ? previous.remainder + Math.abs(delta)
      : Math.max(1, Math.abs(delta));
  const whole = Math.floor(amount);
  return {
    direction,
    remainder: amount - whole,
    steps: whole ? -direction * whole : 0,
  };
}
