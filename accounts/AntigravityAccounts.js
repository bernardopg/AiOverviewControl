// Antigravity accounts tracked as their own providers (`antigravityAccounts`),
// shared by the widget, the settings body and the dashboard. Each entry pins
// one Google account by email: `antigravity-<id>` reads the sessions the
// `antigravity` card already discovers (IDE state databases, the agy CLI token
// files, the keyring) and keeps only that account, so two signed-in accounts
// get two cards, two bar pills and their own notifications.
//
// Stateless and plain JavaScript, like lib/BarWindows.js. It lives in its own
// directory for the reason lib/ and detect/ do (issue #92): a running shell
// caches the file list of every plugin directory it has loaded from, so a
// module added to an existing one cannot load until a restart.
//
// ponytail: 16 accounts, the same ceiling as Claude profiles; a paged account
// manager is the upgrade path if installations need more.

const MAX_ACCOUNTS = 16;
const ID_PATTERN = /^antigravity-[a-z0-9][a-z0-9_-]{0,50}$/;
// Deliberately loose: Google decides what an address is. This only rejects
// values that cannot be one (no "@", spaces, control characters).
const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const CONTROL = /[\x00-\x1f\x7f]/;

// True for the aggregate `antigravity` card and every tracked account.
function isAntigravity(id) {
    return id === "antigravity" || ID_PATTERN.test(String(id || ""));
}

// True for a tracked account ID (never the aggregate card).
function isAccountId(id) {
    return ID_PATTERN.test(String(id || ""));
}

// Canonical email: trimmed and lowercased, or "" when it cannot be one.
function normalizeEmail(value) {
    const email = String(value === undefined || value === null ? "" : value).trim().toLowerCase();
    if (email.length === 0 || email.length > 254 || CONTROL.test(email) || !EMAIL_PATTERN.test(email))
        return "";
    return email;
}

// Parses the saved JSON (or an object) into {id: {name, email}}. Entries with
// an invalid ID, name or email are dropped, as is a second entry for an email
// already tracked, and at most MAX_ACCOUNTS survive.
function parse(value) {
    let source;
    try { source = typeof value === "string" ? JSON.parse(value) : value; }
    catch (error) { return {}; }
    if (!source || typeof source !== "object" || Array.isArray(source)) return {};
    const result = {};
    const emails = [];
    const ids = Object.keys(source);
    for (let i = 0; i < ids.length && Object.keys(result).length < MAX_ACCOUNTS; i++) {
        const id = ids[i];
        const account = source[id];
        if (!ID_PATTERN.test(id) || !account || typeof account !== "object") continue;
        const email = normalizeEmail(account.email);
        if (email.length === 0 || emails.indexOf(email) >= 0) continue;
        const name = typeof account.name === "string" ? account.name.trim() : "";
        if (name.length === 0 || name.length > 80 || CONTROL.test(name)) continue;
        result[id] = {name: name, email: email};
        emails.push(email);
    }
    return result;
}

// A free `antigravity-<slug>` ID for an email: the local part, reduced to the
// allowed characters, with a numeric suffix when the ID is already taken.
function suggestId(email, accounts) {
    const local = normalizeEmail(email).split("@")[0] || "";
    let slug = local.replace(/[^a-z0-9_-]+/g, "-").replace(/^[-_]+|[-_]+$/g, "").slice(0, 40);
    if (slug.length === 0) slug = "account";
    const taken = accounts && typeof accounts === "object" ? accounts : {};
    let id = "antigravity-" + slug;
    for (let n = 2; Object.prototype.hasOwnProperty.call(taken, id); n++)
        id = "antigravity-" + slug + "-" + n;
    return id;
}

// The signed-in accounts an `antigravity` dispatcher item reports, as
// [{email, install, tracked}] in its order, for the settings quick add.
// `accounts` is the parsed tracked map, so already tracked emails are marked.
function discovered(item, accounts) {
    const tracked = [];
    const map = accounts && typeof accounts === "object" ? accounts : {};
    Object.keys(map).forEach(function(id) { tracked.push(map[id].email); });
    const result = [];
    const seen = [];
    const add = function(email, install) {
        const value = normalizeEmail(email);
        if (value.length === 0 || seen.indexOf(value) >= 0) return;
        seen.push(value);
        result.push({email: value, install: String(install || ""), tracked: tracked.indexOf(value) >= 0});
    };
    const list = function(value) {
        const out = [];
        const length = value && typeof value !== "string" ? Number(value.length) || 0 : 0;
        for (let i = 0; i < length; i++) out.push(value[i]);
        return out;
    };
    if (!item || typeof item !== "object") return result;
    list(item.accounts).forEach(function(account) {
        if (account) add(account.email, account.install);
    });
    list(item.accountErrors).forEach(function(error) {
        if (error) add(error.email, error.install);
    });
    return result;
}
