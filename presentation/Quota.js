// Use the displayed windows to rank, even in remaining-quota mode.
function select(mode, entries, requested, id, percent) {
    if (mode === "custom") {
        const result = [];
        for (const key of requested) {
            const entry = entries.find(item => id(item) === key.trim().toLowerCase());
            if (entry) result.push(entry);
        }
        return result;
    }
    let best = null;
    let high = -1;
    const active = [];
    for (const item of entries) {
        const used = percent(item);
        if (used > high) {
            best = item;
            high = used;
        }
        if (used > 0) active.push(item);
    }
    if (mode === "top") return best ? [best] : [];
    return active.length ? active : entries;
}

function remaining(reset, now) {
    const diff = new Date(reset).getTime() - now;
    return reset && Number.isFinite(diff) ? Math.max(0, diff / 60000) : null;
}

function units(minutes) {
    const total = Math.ceil(minutes);
    const hours = Math.floor(total / 60);
    if (hours >= 24) return { d: Math.floor(hours / 24), h: hours % 24 };
    if (hours > 0) return { h: hours, m: total % 60 };
    return { m: total };
}

function sampleMinutes(duration) {
    return duration === 300 ? 175 : duration === 10080 ? 9960 : 20160;
}
