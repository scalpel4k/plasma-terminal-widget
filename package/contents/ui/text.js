.pragma library

// Shell-style words: quotes may appear anywhere in a word, a backslash
// escapes outside single quotes, and an unmatched quote is kept as is.
function parseArguments(text) {
    const out = [];
    const re = /(?:'[^']*'|"(?:\\.|[^"\\])*"|\\.|\S)+/g;
    const part = /'([^']*)'|"((?:\\.|[^"\\])*)"|\\(.)/g;
    let m;
    while ((m = re.exec(text)) !== null) {
        out.push(m[0].replace(part, (s, sq, dq, esc) => sq !== undefined ? sq : dq !== undefined ? dq.replace(/\\([\\"$`])/g, "$1") : esc));
    }
    return out;
}

function expandPath(path, home) {
    if (path.length === 0 || path === "~") {
        return home;
    }
    if (path.startsWith("~/")) {
        return home + path.substring(1);
    }
    if (path.startsWith("$HOME")) {
        return home + path.substring(5);
    }
    return path;
}

// One NAME=value per line; blank lines and comments are skipped.
function parseEnvironment(text) {
    return text.split("\n").map(line => line.trim()).filter(line => line.length > 0 && line.indexOf("=") > 0 && !line.startsWith("#"));
}

function shellQuote(text) {
    return "'" + text.replace(/'/g, "'\\''") + "'";
}

// "/home/me/src" -> "~/src"
function shortPath(dir, home) {
    if (dir === home) {
        return "~";
    }
    return dir.startsWith(home + "/") ? "~" + dir.substring(home.length) : dir;
}
