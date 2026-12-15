.pragma library

// Song data going into the HTML/CSS element's document. Titles come from whatever is playing (any
// web page can set one), so they must never be able to end a string, a rule or the <style> tag.

// For text inside HTML (element content or an attribute value).
function html(s) {
    return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;").replace(/'/g, "&#39;");
}

// A CSS string literal ("…"), safe inside a <style> element: backslashes and quotes are escaped,
// < and > become CSS escapes (so "</style>" can't close the tag) and control characters (line
// breaks included, which would end the string) become spaces.
function cssString(s) {
    return "\"" + String(s)
        .replace(/[\u0000-\u001f\u007f-\u009f\u2028\u2029]/g, " ")
        .replace(/\\/g, "\\\\").replace(/"/g, "\\\"")
        .replace(/</g, "\\3c ").replace(/>/g, "\\3e ") + "\"";
}

// A QML color as CSS.
function cssColor(c) {
    return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a.toFixed(3) + ")";
}
