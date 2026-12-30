.pragma library

// Exact MOvershotBezierEasingCurve 100-float table from Nokia N9 PR1.3
// libmeegotouchcore.so.0.25.9 @ 0x4404beb0 (Project-AmiiGo Easing.kt).
var OVERSHOT = [
    0.000000, 0.000900, 0.003700, 0.008500, 0.015600, 0.025200, 0.037500, 0.053000, 0.071900, 0.094900,
    0.122600, 0.155700, 0.195400, 0.243200, 0.301400, 0.373600, 0.465800, 0.586600, 0.669800, 0.726300,
    0.770000, 0.805700, 0.835800, 0.861800, 0.884500, 0.904600, 0.922500, 0.938400, 0.952800, 0.965700,
    0.977300, 0.987900, 0.997400, 1.006000, 1.013800, 1.020800, 1.027100, 1.032700, 1.037700, 1.042200,
    1.046100, 1.049600, 1.052500, 1.055100, 1.057200, 1.058900, 1.060300, 1.061300, 1.061900, 1.062300,
    1.062300, 1.062100, 1.061500, 1.060700, 1.059700, 1.058400, 1.056800, 1.055000, 1.053000, 1.050800,
    1.048400, 1.045800, 1.043000, 1.039900, 1.036800, 1.034000, 1.031300, 1.028900, 1.026600, 1.024400,
    1.022400, 1.020600, 1.018800, 1.017200, 1.015700, 1.014200, 1.012900, 1.011700, 1.010500, 1.009400,
    1.008400, 1.007500, 1.006600, 1.005800, 1.005100, 1.004400, 1.003800, 1.003200, 1.002700, 1.002300,
    1.001900, 1.001500, 1.001200, 1.000900, 1.000600, 1.000400, 1.000300, 1.000200, 1.000100, 1.000000
];

function overshotBezier(t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    var x = t * 99.0;
    var i = Math.floor(x);
    var f = x - i;
    return OVERSHOT[i] + (OVERSHOT[i + 1] - OVERSHOT[i]) * f;
}

function outExpo(t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    return 1.001 * (1.0 - Math.pow(2.0, -10.0 * t));
}

function inExpo(t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    return Math.pow(2.0, 10.0 * (t - 1.0)) - 0.001;
}

function inBack(t, s) {
    var sv = (s === undefined) ? 1.70158 : s;
    return t * t * ((sv + 1.0) * t - sv);
}

function outBack(t, s) {
    var sv = (s === undefined) ? 1.70158 : s;
    var u = t - 1.0;
    return u * u * ((sv + 1.0) * u + sv) + 1.0;
}

function outQuint(t) {
    var u = t - 1.0;
    return u * u * u * u * u + 1.0;
}

function outSine(t) {
    return Math.sin(t * Math.PI * 0.5);
}

function clamp(v, lo, hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

function shadeHex(hex, factor) {
    if (!hex || hex.length < 7) return "#1e2a38";
    var r = parseInt(hex.substr(1, 2), 16);
    var g = parseInt(hex.substr(3, 2), 16);
    var b = parseInt(hex.substr(5, 2), 16);
    r = clamp(Math.round(r * factor), 0, 255);
    g = clamp(Math.round(g * factor), 0, 255);
    b = clamp(Math.round(b * factor), 0, 255);
    var toHex = function(n) { return (n < 16 ? "0" : "") + n.toString(16); };
    return "#" + toHex(r) + toHex(g) + toHex(b);
}

function formatEventTime(ms) {
    if (!ms || ms <= 0) return "";
    var d = new Date(ms);
    var now = new Date();
    var pad = function(n) { return (n < 10 ? "0" : "") + n; };
    var hm = pad(d.getHours()) + ":" + pad(d.getMinutes());
    if (d.getFullYear() === now.getFullYear() &&
        d.getMonth() === now.getMonth() &&
        d.getDate() === now.getDate()) {
        return hm;
    }
    var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    return d.getDate() + " " + months[d.getMonth()] + " " + hm;
}

function formatDateHeaderDay(d) {
    var days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
    return days[d.getDay()];
}

function formatDateHeaderFull(d) {
    var months = ["January", "February", "March", "April", "May", "June",
                  "July", "August", "September", "October", "November", "December"];
    return d.getDate() + " " + months[d.getMonth()] + " " + d.getFullYear();
}

function ringDistance(offset, page, count) {
    var d = Math.abs(offset - page) % count;
    if (d > count - d) d = count - d;
    return clamp(d, 0.0, 1.0);
}
