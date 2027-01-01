.pragma library

// Catalog of everything that can go into a player. The editor builds its property panel from
// here and the elements read their defaults from here: one single source of truth.
//
// Field types: num (integer), slider (decimal), color, bool, enum, text, code, font, image, path, icon
// `when(p)` hides a field when it makes no sense (p = properties with defaults filled in).
// Colors accept "auto:main", "auto:second", "auto:dark", "auto:light", "auto:text" (+ "/NN" opacity):
// colors taken from the album art that is playing.
//
// Labels are English source strings marked with QT_TR_NOOP; the UI shows them through
// qsTranslate("Schema", …) so they follow the chosen language.

function isOneOf(v, list) { return list.indexOf(v) >= 0; }

var actions = [
    ["playpause", QT_TR_NOOP("Play / pause")], ["previous", QT_TR_NOOP("Previous song")], ["next", QT_TR_NOOP("Next song")],
    ["seekback", QT_TR_NOOP("Back 10 seconds")], ["seekfwd", QT_TR_NOOP("Forward 10 seconds")],
    ["shuffle", QT_TR_NOOP("Shuffle")], ["repeat", QT_TR_NOOP("Repeat")],
    ["volup", QT_TR_NOOP("Volume up")], ["voldown", QT_TR_NOOP("Volume down")], ["mute", QT_TR_NOOP("Mute")],
    ["open", QT_TR_NOOP("Open the music app")], ["gallery", QT_TR_NOOP("Open My players")],
    ["hide", QT_TR_NOOP("Hide the player")], ["collapse", QT_TR_NOOP("Shrink to a bubble")],
    ["menu", QT_TR_NOOP("Open the player menu")], ["like", QT_TR_NOOP("Like (save to your liked songs)")],
    ["sleep", QT_TR_NOOP("Sleep timer (15, 30, 60, 90 min)")]
];

var icons = [
    ["auto", QT_TR_NOOP("Automatic (from the action)")], ["play", QT_TR_NOOP("Play")], ["pause", QT_TR_NOOP("Pause")],
    ["previous", QT_TR_NOOP("Previous")], ["next", QT_TR_NOOP("Next")], ["seekback", QT_TR_NOOP("Rewind")],
    ["seekfwd", QT_TR_NOOP("Fast forward")], ["shuffle", QT_TR_NOOP("Shuffle")], ["repeat", QT_TR_NOOP("Repeat")],
    ["volup", QT_TR_NOOP("Volume")], ["voldown", QT_TR_NOOP("Volume low")], ["mute", QT_TR_NOOP("Mute")],
    ["heart", QT_TR_NOOP("Heart")], ["star", QT_TR_NOOP("Star")], ["note", QT_TR_NOOP("Note")], ["notes", QT_TR_NOOP("Notes")],
    ["paw", QT_TR_NOOP("Paw")], ["sparkle", QT_TR_NOOP("Sparkle")], ["open", QT_TR_NOOP("Open")],
    ["headphones", QT_TR_NOOP("Headphones")], ["cat", QT_TR_NOOP("Cat")], ["moon", QT_TR_NOOP("Moon")],
    ["bolt", QT_TR_NOOP("Bolt")], ["ghost", QT_TR_NOOP("Ghost")], ["minimize", QT_TR_NOOP("Minimize")],
    ["more", QT_TR_NOOP("Menu")], ["heartOutline", QT_TR_NOOP("Heart (outline)")], ["plus", QT_TR_NOOP("Plus")], ["minus", QT_TR_NOOP("Minus")]
];

// Simple shapes that can stand in for an image.
var builtinImages = [
    ["builtin:heart", QT_TR_NOOP("Heart")], ["builtin:star", QT_TR_NOOP("Star")], ["builtin:note", QT_TR_NOOP("Music note")],
    ["builtin:notes", QT_TR_NOOP("Music notes")], ["builtin:bolt", QT_TR_NOOP("Bolt")], ["builtin:cloud", QT_TR_NOOP("Cloud")],
    ["builtin:crown", QT_TR_NOOP("Crown")], ["builtin:paw", QT_TR_NOOP("Paw")], ["builtin:headphones", QT_TR_NOOP("Headphones")]
];
// Not offered any more; the players that have one keep it.
var retiredImages = [
    ["builtin:cat", QT_TR_NOOP("Kitty (wags its tail)")], ["builtin:sparkle", QT_TR_NOOP("Sparkle")], ["builtin:moon", QT_TR_NOOP("Moon")],
    ["builtin:flower", QT_TR_NOOP("Flower")], ["builtin:bow", QT_TR_NOOP("Bow")], ["builtin:ghost", QT_TR_NOOP("Ghost")]
];

// Fonts bundled with the app (they look the same on every computer).
var bundledFonts = ["Libre Franklin", "Adwaita Sans", "Manrope", "Selawik", "League Gothic", "Libre Caslon Text", "Noto Serif Display",
                    "Chomsky", "Neco Hand", "Comic Neue", "Adwaita Mono", "Courier Prime", "Departure Mono", "Bedstead", "VT323", "DSEG7 Classic"];

function shapeUses(p, list) { return isOneOf(p.shape, list); }

// How a text changes into the next one (texts and lyrics share them).
var textTransitions = [
    ["none", QT_TR_NOOP("Just switch")], ["fade", QT_TR_NOOP("Fade")], ["slide", QT_TR_NOOP("Slide up")],
    ["slidedown", QT_TR_NOOP("Slide down")], ["slideleft", QT_TR_NOOP("Slide in from the right")],
    ["slideright", QT_TR_NOOP("Slide in from the left")], ["zoom", QT_TR_NOOP("Zoom in")], ["zoomout", QT_TR_NOOP("Zoom out")],
    ["blur", QT_TR_NOOP("Blur in")], ["flip", QT_TR_NOOP("Flip")], ["bounce", QT_TR_NOOP("Bounce in")],
    ["typewriter", QT_TR_NOOP("Typewriter")], ["scramble", QT_TR_NOOP("Decode (scrambled letters)")],
    ["wave", QT_TR_NOOP("Letters wave in")]
];

// Fields are grouped like in a regular graphic editor; `g` picks the group.
var groups = {
    shape: QT_TR_NOOP("Shape"), fill: QT_TR_NOOP("Fill"), border: QT_TR_NOOP("Border"), effects: QT_TR_NOOP("Effects"),
    record: QT_TR_NOOP("Record"), empty: QT_TR_NOOP("Without album art"), content: QT_TR_NOOP("Content"),
    typography: QT_TR_NOOP("Typography"), layout: QT_TR_NOOP("Layout"), outline: QT_TR_NOOP("Outline"),
    look: QT_TR_NOOP("Look"), knob: QT_TR_NOOP("Knob"), behavior: QT_TR_NOOP("Behavior"), details: QT_TR_NOOP("Details"),
    motion: QT_TR_NOOP("Motion"), sound: QT_TR_NOOP("Sound"), options: QT_TR_NOOP("Options"), slider: QT_TR_NOOP("Slider"),
    material: QT_TR_NOOP("Glass & depth")
};
function groupOf(f) { return f.g || "look"; }

// How a picture is printed or shown (album art and images; built-in stickers are drawn, not pictures).
function isPicture(p) { return String(p.src).indexOf("builtin:") !== 0; }
var looks = ["mono", "duotone", "halftone", "lines", "dither", "pixels", "mosaic"]; // (in the order print.frag counts them)
var lookFields = [
    { k: "look", l: QT_TR_NOOP("Printed as"), t: "enum", d: "none", g: "look", opts: [
        ["none", QT_TR_NOOP("The picture as it is")], ["mono", QT_TR_NOOP("Black and white")], ["duotone", QT_TR_NOOP("Two inks")],
        ["halftone", QT_TR_NOOP("Newspaper dots")], ["lines", QT_TR_NOOP("Engraving lines")], ["dither", QT_TR_NOOP("1-bit screen (old computers)")],
        ["pixels", QT_TR_NOOP("Big pixels")], ["mosaic", QT_TR_NOOP("Teletext blocks")]],
      when: function (p) { return isPicture(p); } },
    { k: "ink", l: QT_TR_NOOP("Ink"), t: "color", d: "#ff1a1a1a", g: "look",
      when: function (p) { return isPicture(p) && isOneOf(p.look, ["duotone", "halftone", "lines", "dither"]); } },
    { k: "paper", l: QT_TR_NOOP("Paper (can be see-through)"), t: "color", d: "#fff4efe4", g: "look",
      when: function (p) { return isPicture(p) && isOneOf(p.look, ["duotone", "halftone", "lines", "dither"]); } },
    { k: "cell", l: QT_TR_NOOP("Size of the dots, lines or blocks (px)"), t: "slider", d: 4, min: 1, max: 24, step: 0.5, g: "look",
      when: function (p) { return isPicture(p) && isOneOf(p.look, ["halftone", "lines", "dither", "pixels", "mosaic"]); } },
    { k: "angle", l: QT_TR_NOOP("Angle"), t: "num", d: 45, min: -180, max: 180, g: "look",
      when: function (p) { return isPicture(p) && isOneOf(p.look, ["halftone", "lines"]); } },
    { k: "contrast", l: QT_TR_NOOP("Contrast"), t: "slider", d: 1.15, min: 0.2, max: 3, step: 0.05, g: "look",
      when: function (p) { return isPicture(p) && p.look !== "none"; } },
    { k: "levels", l: QT_TR_NOOP("Shades of each color"), t: "num", d: 6, min: 2, max: 16, g: "look",
      when: function (p) { return isPicture(p) && p.look === "pixels"; } }
];

var types = {
    frame: {
        label: QT_TR_NOOP("Shape"), icon: "frame", short: QT_TR_NOOP("Backgrounds, borders, clouds, SVG"), size: [320, 120],
        description: QT_TR_NOOP("Background, border or any shape: cloud, HUD, pixel, heart, your own SVG…"),
        fields: [
            { k: "shape", l: QT_TR_NOOP("Shape"), t: "enum", d: "rect", g: "shape", opts: [
                ["rect", QT_TR_NOOP("Rectangle")], ["circle", QT_TR_NOOP("Ellipse")], ["squircle", QT_TR_NOOP("Squircle (app icon)")],
                ["morph", QT_TR_NOOP("Morphing shape (music)")], ["blob", QT_TR_NOOP("Blob")],
                ["cloud", QT_TR_NOOP("Cloud")], ["scallop", QT_TR_NOOP("Scallop")], ["wave", QT_TR_NOOP("Wavy")],
                ["chamfer", QT_TR_NOOP("Chamfered")], ["tech", QT_TR_NOOP("Futuristic (HUD)")], ["brackets", QT_TR_NOOP("Corner brackets")],
                ["pixel", QT_TR_NOOP("Pixel art")], ["ticket", QT_TR_NOOP("Ticket")], ["bubble", QT_TR_NOOP("Speech bubble")],
                ["heart", QT_TR_NOOP("Heart")], ["star", QT_TR_NOOP("Star")], ["polygon", QT_TR_NOOP("Polygon")],
                ["custom", QT_TR_NOOP("My SVG (path)")], ["mask", QT_TR_NOOP("Cut out by an image")]] },
            { k: "radius", l: QT_TR_NOOP("Corner radius"), t: "corners", d: 22, min: 0, max: 400, g: "shape",
              when: function (p) { return p.shape === "rect"; } },
            { k: "radius", l: QT_TR_NOOP("Corner / cut size"), t: "num", d: 22, min: 0, max: 400, g: "shape",
              when: function (p) { return shapeUses(p, ["chamfer", "tech", "brackets", "ticket", "bubble"]); } },
            { k: "corners", l: "", t: "hidden", d: null, g: "shape" },
            { k: "radiusMode", l: QT_TR_NOOP("When the player is resized"), t: "enum", d: "fixed", g: "shape", opts: [
                ["fixed", QT_TR_NOOP("Corners keep their size")], ["scale", QT_TR_NOOP("Corners grow and shrink with it")]],
              when: function (p) { return shapeUses(p, ["rect", "chamfer", "tech", "brackets", "ticket", "bubble", "cloud", "scallop", "wave", "pixel"]); } },
            { k: "exponent", l: QT_TR_NOOP("Corner smoothness"), t: "slider", d: 4.5, min: 2.5, max: 12, step: 0.5, g: "shape",
              when: function (p) { return p.shape === "squircle"; } },
            { k: "bump", l: QT_TR_NOOP("Detail size"), t: "num", d: 16, min: 2, max: 120, g: "shape",
              when: function (p) { return shapeUses(p, ["cloud", "scallop", "wave", "pixel", "ticket", "bubble"]); } },
            { k: "sides", l: QT_TR_NOOP("Points / sides"), t: "num", d: 5, min: 3, max: 32, g: "shape",
              when: function (p) { return shapeUses(p, ["star", "polygon"]); } },
            { k: "inner", l: QT_TR_NOOP("Star depth"), t: "slider", d: 0.5, min: 0.1, max: 0.95, step: 0.05, g: "shape",
              when: function (p) { return p.shape === "star"; } },
            { k: "morphForms", l: QT_TR_NOOP("Forms it morphs between"), t: "enum", d: "floral", g: "shape", opts: [
                ["soft", QT_TR_NOOP("Soft (circle, squircle, blob)")], ["floral", QT_TR_NOOP("Floral (circle, flower, star)")],
                ["geometric", QT_TR_NOOP("Geometric (squircle, triangle, star)")], ["bubbly", QT_TR_NOOP("Bubbly (blob, cloud, flower)")],
                ["techno", QT_TR_NOOP("Techno (gear, squircle, star)")]],
              when: function (p) { return p.shape === "morph"; } },
            { k: "morphTrigger", l: QT_TR_NOOP("Changes form"), t: "enum", d: "beat", g: "shape", opts: [
                ["beat", QT_TR_NOOP("On the beats")], ["time", QT_TR_NOOP("Every few seconds")], ["bass", QT_TR_NOOP("Following the bass")]],
              when: function (p) { return p.shape === "morph"; } },
            { k: "morphSeconds", l: QT_TR_NOOP("Seconds between forms"), t: "slider", d: 3, min: 1, max: 15, step: 0.5, g: "shape",
              when: function (p) { return p.shape === "morph" && p.morphTrigger === "time"; } },
            { k: "liquid", l: QT_TR_NOOP("Dance with the music"), t: "bool", d: false, g: "shape", when: function (p) { return p.shape === "blob"; } },
            { k: "wobble", l: QT_TR_NOOP("How much the music deforms it"), t: "slider", d: 0.6, min: 0, max: 1, step: 0.05, g: "shape",
              when: function (p) { return p.shape === "morph" || (p.shape === "blob" && p.liquid); } },
            { k: "path", l: QT_TR_NOOP("SVG path (d attribute)"), t: "path", d: "M50 5 L95 50 L50 95 L5 50 Z", g: "shape",
              hint: QT_TR_NOOP("Paste the 'd' of any <path>, or import an .svg file"),
              when: function (p) { return p.shape === "custom"; } },
            { k: "viewBox", l: QT_TR_NOOP("viewBox (optional)"), t: "text", d: "", g: "shape", when: function (p) { return p.shape === "custom"; } },
            { k: "keepAspect", l: QT_TR_NOOP("Keep proportions"), t: "bool", d: false, g: "shape", when: function (p) { return p.shape === "custom"; } },
            // Like SVG: parts drawn over each other stay filled unless told otherwise.
            { k: "fillRule", l: QT_TR_NOOP("Where parts overlap"), t: "enum", d: "nonzero", g: "shape", opts: [
                ["nonzero", QT_TR_NOOP("Stay filled (holes go the other way round)")], ["evenodd", QT_TR_NOOP("Cut a hole")]],
              when: function (p) { return p.shape === "custom"; } },
            { k: "maskImage", l: QT_TR_NOOP("Cut-out image (uses its transparency)"), t: "image", d: "", assetsOnly: true, g: "shape",
              when: function (p) { return p.shape === "mask"; } },

            { k: "fillType", l: QT_TR_NOOP("Fill"), g: "fill", t: "enum", d: "linear", opts: [
                ["solid", QT_TR_NOOP("Solid color")], ["linear", QT_TR_NOOP("Gradient")], ["radial", QT_TR_NOOP("Radial gradient")],
                ["conic", QT_TR_NOOP("Conic gradient")], ["image", QT_TR_NOOP("Image")], ["cover", QT_TR_NOOP("Album art (blurred)")],
                ["none", QT_TR_NOOP("None")]],
              when: function (p) { return p.shape !== "brackets"; } },
            { k: "fill", l: QT_TR_NOOP("Color"), g: "fill", t: "color", d: "#ee1d1a2b", when: function (p) { return p.shape !== "brackets" && isOneOf(p.fillType, ["solid", "linear", "radial", "conic"]); } },
            { k: "fill2", l: QT_TR_NOOP("Color 2"), g: "fill", t: "color", d: "#ee2b2140", when: function (p) { return p.shape !== "brackets" && isOneOf(p.fillType, ["linear", "radial", "conic"]); } },
            { k: "fill3", l: QT_TR_NOOP("Color 3 (optional)"), g: "fill", t: "color", d: "", optional: true, when: function (p) { return p.shape !== "brackets" && isOneOf(p.fillType, ["linear", "radial", "conic"]); } },
            { k: "angle", l: QT_TR_NOOP("Gradient angle"), g: "fill", t: "num", d: 180, min: 0, max: 360, when: function (p) { return isOneOf(p.fillType, ["linear", "conic"]); } },
            { k: "spin", l: QT_TR_NOOP("Spin the gradient (seconds per turn, 0 = still)"), g: "fill", t: "slider", d: 0, min: 0, max: 20, step: 0.5,
              when: function (p) { return p.fillType === "conic"; } },
            { k: "fillImage", l: QT_TR_NOOP("Background image"), g: "fill", t: "image", d: "", assetsOnly: true, when: function (p) { return p.fillType === "image"; } },
            { k: "fillBlur", l: QT_TR_NOOP("Image blur"), g: "fill", t: "slider", d: 0.6, min: 0, max: 1, step: 0.05, when: function (p) { return isOneOf(p.fillType, ["image", "cover"]); } },
            { k: "fillDim", l: QT_TR_NOOP("Darken the image"), g: "fill", t: "slider", d: 0.35, min: 0, max: 1, step: 0.05, when: function (p) { return isOneOf(p.fillType, ["image", "cover"]); } },

            { k: "strokeType", l: QT_TR_NOOP("Border"), g: "border", t: "enum", d: "solid", opts: [
                ["solid", QT_TR_NOOP("Solid color")], ["gradient", QT_TR_NOOP("Gradient")],
                ["conic", QT_TR_NOOP("Spinning gradient (neon)")], ["none", QT_TR_NOOP("No border")]],
              when: function (p) { return p.shape !== "mask"; } },
            { k: "stroke", l: QT_TR_NOOP("Border color"), g: "border", t: "color", d: "#40ffffff", when: function (p) { return p.shape !== "mask" && p.strokeType !== "none"; } },
            { k: "stroke2", l: QT_TR_NOOP("Border color 2"), g: "border", t: "color", d: "#ffb07cff", when: function (p) { return p.shape !== "mask" && isOneOf(p.strokeType, ["gradient", "conic"]); } },
            { k: "stroke3", l: QT_TR_NOOP("Border color 3 (optional)"), g: "border", t: "color", d: "", optional: true, when: function (p) { return p.shape !== "mask" && isOneOf(p.strokeType, ["gradient", "conic"]); } },
            { k: "strokeWidth", l: QT_TR_NOOP("Border width"), g: "border", t: "slider", d: 1.5, min: 0.5, max: 24, step: 0.5, when: function (p) { return p.shape !== "mask" && p.strokeType !== "none"; } },
            { k: "strokeSpin", l: QT_TR_NOOP("Neon speed (seconds per turn)"), g: "border", t: "slider", d: 3, min: 0.5, max: 20, step: 0.5, when: function (p) { return p.strokeType === "conic"; } },
            { k: "dash", l: QT_TR_NOOP("Line"), g: "border", t: "enum", d: "none", opts: [["none", QT_TR_NOOP("Solid")], ["dashed", QT_TR_NOOP("Dashed")], ["dotted", QT_TR_NOOP("Dotted")]],
              when: function (p) { return p.shape !== "mask" && p.strokeType !== "none"; } },
            { k: "dashSpeed", l: QT_TR_NOOP("Marching dashes"), g: "border", t: "slider", d: 0, min: 0, max: 5, step: 0.25,
              when: function (p) { return p.strokeType !== "none" && p.dash !== "none"; } },
            { k: "dashLength", l: QT_TR_NOOP("Dash length"), t: "slider", d: 3, min: 0.5, max: 20, step: 0.5, g: "border",
              when: function (p) { return p.strokeType !== "none" && p.dash === "dashed"; } },
            { k: "dashGap", l: QT_TR_NOOP("Gap between dashes"), t: "slider", d: 2.5, min: 0.5, max: 20, step: 0.5, g: "border",
              when: function (p) { return p.strokeType !== "none" && p.dash !== "none"; } },
            { k: "blurBehind", l: QT_TR_NOOP("Glass: blur what is behind (KDE)"), t: "bool", d: false, g: "effects" },
            { k: "gloss", l: QT_TR_NOOP("Glossy shine"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, g: "material" },
            { k: "glossSize", l: QT_TR_NOOP("Shine height"), t: "slider", d: 0.48, min: 0.15, max: 0.9, step: 0.01, g: "material",
              when: function (p) { return p.gloss > 0; } },
            { k: "bevel", l: QT_TR_NOOP("3D edge (bevel)"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, g: "material" },
            { k: "bevelStyle", l: QT_TR_NOOP("Edge style"), t: "enum", d: "soft", g: "material", opts: [
                ["soft", QT_TR_NOOP("Rounded, raised")], ["sunken", QT_TR_NOOP("Rounded, sunken")],
                ["hard", QT_TR_NOOP("Classic, raised (old desktops)")], ["hardsunken", QT_TR_NOOP("Classic, sunken")]],
              when: function (p) { return p.bevel > 0; } },
            { k: "bevelSize", l: QT_TR_NOOP("Edge size"), t: "num", d: 6, min: 1, max: 60, g: "material", when: function (p) { return p.bevel > 0; } },
            { k: "innerGlow", l: QT_TR_NOOP("Inner glow"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, g: "material" },
            { k: "innerGlowColor", l: QT_TR_NOOP("Inner glow color"), t: "color", d: "#ccffffff", g: "material",
              when: function (p) { return p.innerGlow > 0; } }
        ]
    },
    cover: {
        label: QT_TR_NOOP("Album art"), icon: "album", short: QT_TR_NOOP("Square, round or spinning like vinyl"), size: [96, 96],
        description: QT_TR_NOOP("The art of the song that is playing: square, round, spinning like vinyl…"),
        fields: [
            { k: "shape", l: QT_TR_NOOP("Shape"), t: "enum", d: "rounded", g: "shape", opts: [["rounded", QT_TR_NOOP("Rectangle")], ["circle", QT_TR_NOOP("Circle")]] },
            { k: "radius", l: QT_TR_NOOP("Corner radius"), t: "corners", d: 14, min: 0, max: 400, g: "shape", when: function (p) { return p.shape !== "circle"; } },
            { k: "corners", l: "", t: "hidden", d: null, g: "shape" },
            { k: "radiusMode", l: QT_TR_NOOP("When the player is resized"), t: "enum", d: "fixed", g: "shape", opts: [
                ["fixed", QT_TR_NOOP("Corners keep their size")], ["scale", QT_TR_NOOP("Corners grow and shrink with it")]],
              when: function (p) { return p.shape !== "circle"; } },
            { k: "transition", l: QT_TR_NOOP("When the song changes"), t: "enum", d: "fade", g: "behavior", opts: [
                ["none", QT_TR_NOOP("Just switch")], ["fade", QT_TR_NOOP("Crossfade")], ["slideleft", QT_TR_NOOP("Slide in from the side")],
                ["slideup", QT_TR_NOOP("Slide up")], ["push", QT_TR_NOOP("Push the old one out")], ["zoom", QT_TR_NOOP("Zoom in")],
                ["flip", QT_TR_NOOP("Flip like a card")], ["spin", QT_TR_NOOP("Spin in")], ["blur", QT_TR_NOOP("Blur in")]] },
            { k: "transitionTime", l: QT_TR_NOOP("Transition length (ms)"), t: "num", d: 420, min: 80, max: 3000, g: "behavior",
              when: function (p) { return p.transition !== "none"; } },
            { k: "gloss", l: QT_TR_NOOP("Glossy shine"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, g: "material" },
            { k: "spin", l: QT_TR_NOOP("Spin like vinyl"), t: "bool", d: false, g: "record" },
            { k: "spinSeconds", l: QT_TR_NOOP("Seconds per turn"), t: "slider", d: 8, min: 1, max: 30, step: 0.5, g: "record", when: function (p) { return p.spin; } },
            { k: "hole", l: QT_TR_NOOP("Vinyl hole"), t: "bool", d: false, g: "record" },
            { k: "holeSize", l: QT_TR_NOOP("Hole size"), t: "slider", d: 0.16, min: 0.04, max: 0.6, step: 0.01, g: "record", when: function (p) { return p.hole; } },
            { k: "holeColor", l: QT_TR_NOOP("Hole color"), t: "color", d: "#ff1a1a1a", g: "record", when: function (p) { return p.hole; } },
            { k: "borderWidth", l: QT_TR_NOOP("Border width"), t: "num", d: 0, min: 0, max: 30, g: "border" },
            { k: "borderColor", l: QT_TR_NOOP("Border color"), t: "color", d: "#ffffffff", g: "border", when: function (p) { return p.borderWidth > 0; } },
            { k: "placeholder", l: QT_TR_NOOP("Color when there is no art"), t: "color", d: "#ff8b5cf6", g: "empty" },
            { k: "placeholderImage", l: QT_TR_NOOP("Image when there is no art"), t: "image", d: "", assetsOnly: true, g: "empty" }
        ].concat(lookFields)
    },
    text: {
        label: QT_TR_NOOP("Text"), icon: "text", short: QT_TR_NOOP("Title, artist, time, clock or your words"), size: [200, 24],
        description: QT_TR_NOOP("Title, artist, time, clock… or any text of yours."),
        fields: [
            { k: "text", l: QT_TR_NOOP("Text"), g: "content", t: "text", d: "{title}",
              hint: "{title} {artist} {album} {position} {duration} {remaining} {player} {status} {time} {hour} {ampm} {minute} {weekday} {day} {date} {volume} {sleep}" },
            { k: "font", l: QT_TR_NOOP("Font"), g: "typography", t: "font", d: "" },
            { k: "size", l: QT_TR_NOOP("Size"), g: "typography", t: "num", d: 16, min: 6, max: 160 },
            { k: "color", l: QT_TR_NOOP("Color"), g: "typography", t: "color", d: "#ffffffff" },
            { k: "weight", l: QT_TR_NOOP("Weight"), g: "typography", t: "enum", d: "400", opts: [["300", QT_TR_NOOP("Light")], ["400", QT_TR_NOOP("Regular")], ["500", QT_TR_NOOP("Medium")], ["600", QT_TR_NOOP("Semibold")], ["700", QT_TR_NOOP("Bold")], ["900", QT_TR_NOOP("Black")]] },
            { k: "italic", l: QT_TR_NOOP("Italic"), g: "typography", t: "bool", d: false },
            { k: "uppercase", l: QT_TR_NOOP("UPPERCASE"), g: "typography", t: "bool", d: false },
            // No default: on by itself when the text shows a time that counts (see tabularDigits).
            { k: "tabular", l: QT_TR_NOOP("Same width for every digit"), g: "typography", t: "bool",
              auto: function (p) { return clockText(p.text); },
              hint: QT_TR_NOOP("Times stop shifting as they count. On by itself for {position}, {duration}, {remaining}, {time}, {hour} and {minute}.") },
            { k: "spacing", l: QT_TR_NOOP("Letter spacing"), g: "typography", t: "slider", d: 0, min: -2, max: 16, step: 0.5 },
            { k: "align", l: QT_TR_NOOP("Alignment"), g: "layout", t: "enum", d: "left", opts: [["left", QT_TR_NOOP("Left")], ["center", QT_TR_NOOP("Center")], ["right", QT_TR_NOOP("Right")]] },
            { k: "overflow", l: QT_TR_NOOP("When it does not fit"), g: "layout", t: "enum", d: "marquee", opts: [["marquee", QT_TR_NOOP("Scroll (marquee)")], ["elide", QT_TR_NOOP("Cut with …")], ["wrap", QT_TR_NOOP("Wrap lines")], ["shrink", QT_TR_NOOP("Shrink the font")], ["fit", QT_TR_NOOP("Wrap and shrink to fit")]] },
            { k: "minSize", l: QT_TR_NOOP("Smallest size"), g: "layout", t: "num", d: 12, min: 6, max: 160, when: function (p) { return p.overflow === "fit"; } },
            { k: "valign", l: QT_TR_NOOP("Vertical alignment"), g: "layout", t: "enum", d: "middle", opts: [["top", QT_TR_NOOP("Top")], ["middle", QT_TR_NOOP("Middle")], ["bottom", QT_TR_NOOP("Bottom")]] },
            { k: "lineHeight", l: QT_TR_NOOP("Line height"), g: "layout", t: "slider", d: 1, min: 0.7, max: 2.5, step: 0.05, when: function (p) { return p.overflow === "wrap" || p.overflow === "fit"; } },
            { k: "transition", l: QT_TR_NOOP("When the song changes"), g: "behavior", t: "enum", d: "slide", opts: textTransitions },
            { k: "transitionTime", l: QT_TR_NOOP("Transition length (ms)"), g: "behavior", t: "num", d: 450, min: 80, max: 4000,
              when: function (p) { return p.transition !== "none"; } },
            { k: "outline", l: QT_TR_NOOP("Outline"), g: "outline", t: "enum", d: "none", opts: [["none", QT_TR_NOOP("None")], ["outline", QT_TR_NOOP("Outline")], ["raised", QT_TR_NOOP("Raised")], ["sunken", QT_TR_NOOP("Sunken")]] },
            { k: "outlineColor", l: QT_TR_NOOP("Outline color"), g: "outline", t: "color", d: "#cc000000", when: function (p) { return p.outline !== "none"; } }
        ]
    },
    progress: {
        label: QT_TR_NOOP("Progress bar"), icon: "progress", short: QT_TR_NOOP("Song time or volume as a bar, ring, wave"), size: [220, 14],
        description: QT_TR_NOOP("Song time or volume: bar, wave, ring, dots…"),
        fields: [
            { k: "source", l: QT_TR_NOOP("Shows"), g: "content", t: "enum", d: "position", opts: [["position", QT_TR_NOOP("Song time")], ["appVolume", QT_TR_NOOP("Music app volume")], ["volume", QT_TR_NOOP("System volume")]] },
            { k: "style", l: QT_TR_NOOP("Style"), g: "content", t: "enum", d: "bar", opts: [
                ["bar", QT_TR_NOOP("Bar")], ["line", QT_TR_NOOP("Thin line")], ["glow", QT_TR_NOOP("Neon")], ["wave", QT_TR_NOOP("Wave (Android style)")],
                ["ring", QT_TR_NOOP("Ring (circle)")], ["dots", QT_TR_NOOP("Dots")], ["segments", QT_TR_NOOP("Blocks (pixel)")]] },
            { k: "color", l: QT_TR_NOOP("Color"), t: "color", d: "#ffff8fc7" },
            { k: "color2", l: QT_TR_NOOP("Color 2 (gradient)"), t: "color", d: "#ffb07cff" },
            { k: "track", l: QT_TR_NOOP("Track color"), t: "color", d: "#33ffffff" },
            { k: "thickness", l: QT_TR_NOOP("Thickness"), t: "num", d: 6, min: 1, max: 60 },
            { k: "ends", l: QT_TR_NOOP("Ends"), t: "enum", d: "round", opts: [["round", QT_TR_NOOP("Round")], ["square", QT_TR_NOOP("Straight")]],
              when: function (p) { return p.style !== "dots"; } },
            { k: "edge", l: QT_TR_NOOP("Place in its box"), t: "enum", d: "center", opts: [
                ["center", QT_TR_NOOP("In the middle")], ["top", QT_TR_NOOP("Along the top edge")], ["bottom", QT_TR_NOOP("Along the bottom edge")]],
              when: function (p) { return p.style !== "ring"; } },
            { k: "knob", l: QT_TR_NOOP("Drag knob"), g: "knob", t: "bool", d: true, when: function (p) { return !isOneOf(p.style, ["dots", "segments"]); } },
            { k: "knobColor", l: QT_TR_NOOP("Knob color"), t: "color", d: "#ffffffff", g: "knob", when: function (p) { return p.knob && !isOneOf(p.style, ["dots", "segments"]); } },
            { k: "knobSize", l: QT_TR_NOOP("Knob size"), t: "slider", d: 1, min: 0.4, max: 3, step: 0.05, g: "knob", when: function (p) { return p.knob && !isOneOf(p.style, ["dots", "segments"]); } },
            { k: "interactive", l: QT_TR_NOOP("Click/drag to change"), g: "behavior", t: "bool", d: true }
        ]
    },
    button: {
        label: QT_TR_NOOP("Button"), icon: "touch", short: QT_TR_NOOP("Play, skip, like, shuffle, menu…"), size: [40, 40],
        description: QT_TR_NOOP("Play, skip, shuffle, volume… with an icon or your own image."),
        fields: [
            { k: "action", l: QT_TR_NOOP("Action"), g: "content", t: "enum", d: "playpause", opts: actions },
            { k: "style", l: QT_TR_NOOP("Style"), t: "enum", d: "circle", opts: [["plain", QT_TR_NOOP("Icon only")], ["circle", QT_TR_NOOP("Circle")], ["rounded", QT_TR_NOOP("Rounded square")], ["outline", QT_TR_NOOP("Outline")], ["glossy", QT_TR_NOOP("Glossy glass (orb)")]] },
            { k: "icon", l: QT_TR_NOOP("Icon"), g: "content", t: "enum", d: "auto", opts: icons },
            { k: "image", l: QT_TR_NOOP("Image instead of the icon"), g: "content", t: "image", d: "", assetsOnly: true },
            { k: "imageOn", l: QT_TR_NOOP("Image while playing / on"), g: "content", t: "image", d: "", assetsOnly: true, when: function (p) { return p.image !== ""; } },
            { k: "imageDown", l: QT_TR_NOOP("Image while pressed"), g: "content", t: "image", d: "", assetsOnly: true, when: function (p) { return p.image !== ""; } },
            { k: "pixelated", l: QT_TR_NOOP("Pixel art (no smoothing)"), g: "content", t: "bool", d: false, when: function (p) { return p.image !== ""; } },
            { k: "color", l: QT_TR_NOOP("Icon color"), t: "color", d: "#ffffffff" },
            { k: "bg", l: QT_TR_NOOP("Background color"), t: "color", d: "#33ffffff", when: function (p) { return isOneOf(p.style, ["circle", "rounded", "glossy"]); } },
            { k: "activeColor", l: QT_TR_NOOP("Color when on"), t: "color", d: "#ffff8fc7" },
            { k: "iconScale", l: QT_TR_NOOP("Icon size"), t: "slider", d: 0.55, min: 0.2, max: 1.2, step: 0.05 },
            { k: "radius", l: QT_TR_NOOP("Corner roundness"), t: "slider", d: 0.28, min: 0, max: 0.5, step: 0.02, when: function (p) { return p.style === "rounded"; } },
            { k: "gloss", l: QT_TR_NOOP("Glossy shine"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, g: "material",
              when: function (p) { return isOneOf(p.style, ["circle", "rounded", "glossy"]); } },
            { k: "bevel", l: QT_TR_NOOP("3D edge (bevel)"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, g: "material",
              when: function (p) { return isOneOf(p.style, ["circle", "rounded"]); } },
            { k: "bevelStyle", l: QT_TR_NOOP("Edge style"), t: "enum", d: "soft", g: "material", opts: [
                ["soft", QT_TR_NOOP("Rounded, raised")], ["sunken", QT_TR_NOOP("Rounded, sunken")],
                ["hard", QT_TR_NOOP("Classic, raised (old desktops)")], ["hardsunken", QT_TR_NOOP("Classic, sunken")]],
              when: function (p) { return p.bevel > 0 && isOneOf(p.style, ["circle", "rounded"]); } },
            { k: "press", l: QT_TR_NOOP("When pressed"), t: "enum", d: "squish", g: "behavior", opts: [
                ["squish", QT_TR_NOOP("Squish")], ["bounce", QT_TR_NOOP("Bounce")], ["pop", QT_TR_NOOP("Pop")],
                ["spin", QT_TR_NOOP("Spin the icon")], ["jelly", QT_TR_NOOP("Jelly")], ["none", QT_TR_NOOP("Nothing")]] },
            { k: "hover", l: QT_TR_NOOP("Under the mouse"), t: "enum", d: "grow", g: "behavior", opts: [
                ["grow", QT_TR_NOOP("Grow")], ["lift", QT_TR_NOOP("Lift")], ["glow", QT_TR_NOOP("Light up")], ["none", QT_TR_NOOP("Nothing")]] },
            { k: "ripple", l: QT_TR_NOOP("Play the player's click effect"), t: "bool", d: true, g: "behavior" }
        ]
    },
    visualizer: {
        label: QT_TR_NOOP("Sound visualizer"), icon: "bars", short: QT_TR_NOOP("Bars, waves and rings that dance"), size: [200, 60],
        description: QT_TR_NOOP("Bars, waves, rays and rings that dance to the music."),
        fields: [
            { k: "style", l: QT_TR_NOOP("Style"), g: "content", t: "enum", d: "bars", opts: [
                ["bars", QT_TR_NOOP("Bars")], ["mirror", QT_TR_NOOP("Mirrored bars")], ["wave", QT_TR_NOOP("Wave")], ["radial", QT_TR_NOOP("Rays (circle)")],
                ["circle", QT_TR_NOOP("Pulsing ring")], ["dots", QT_TR_NOOP("Dots (LED)")], ["scope", QT_TR_NOOP("Oscilloscope")]] },
            { k: "bands", l: QT_TR_NOOP("Number of bars"), g: "content", t: "num", d: 32, min: 4, max: 96 },
            { k: "color", l: QT_TR_NOOP("Color"), t: "color", d: "#ffff8fc7" },
            { k: "color2", l: QT_TR_NOOP("Color 2"), t: "color", d: "#ff7dd3fc" },
            { k: "rainbow", l: QT_TR_NOOP("Rainbow"), t: "bool", d: false },
            { k: "symmetric", l: QT_TR_NOOP("Bass in the middle"), g: "details", t: "bool", d: false, when: function (p) { return isOneOf(p.style, ["bars", "mirror", "dots", "wave"]); } },
            { k: "gap", l: QT_TR_NOOP("Gap between bars"), g: "details", t: "slider", d: 0.35, min: 0, max: 0.9, step: 0.05, when: function (p) { return !isOneOf(p.style, ["wave", "circle", "scope"]); } },
            { k: "roundness", l: QT_TR_NOOP("Roundness"), g: "details", t: "slider", d: 1, min: 0, max: 1, step: 0.1, when: function (p) { return !isOneOf(p.style, ["wave", "circle", "scope"]); } },
            { k: "lineWidth", l: QT_TR_NOOP("Line width"), g: "details", t: "slider", d: 2, min: 0.5, max: 10, step: 0.5, when: function (p) { return isOneOf(p.style, ["wave", "circle", "scope"]); } },
            { k: "innerRadius", l: QT_TR_NOOP("Inner radius"), g: "details", t: "slider", d: 0.5, min: 0.1, max: 0.9, step: 0.05, when: function (p) { return isOneOf(p.style, ["radial", "circle"]); } },
            { k: "gain", l: QT_TR_NOOP("Intensity"), g: "details", t: "slider", d: 1, min: 0.2, max: 3, step: 0.1 },
            { k: "peaks", l: QT_TR_NOOP("Falling peaks"), g: "details", t: "bool", d: false, when: function (p) { return p.style === "bars"; } },
            { k: "fill", l: QT_TR_NOOP("Filled"), g: "details", t: "bool", d: true, when: function (p) { return isOneOf(p.style, ["wave", "circle"]); } },
            { k: "addBars", l: QT_TR_NOOP("When resized, add bars instead of widening them"), g: "details", t: "bool", d: true,
              when: function (p) { return isOneOf(p.style, ["bars", "mirror", "dots", "radial"]); } }
        ]
    },
    orb: {
        label: QT_TR_NOOP("Bass orb"), icon: "orb", short: QT_TR_NOOP("A ball that pulses with the bass"), size: [140, 140],
        description: QT_TR_NOOP("The ball that pulses with the bass and sends out waves on every beat."),
        fields: [
            { k: "color", l: QT_TR_NOOP("Center color"), t: "color", d: "#ffffb3d9" },
            { k: "color2", l: QT_TR_NOOP("Edge color"), t: "color", d: "#ff8b5cf6" },
            { k: "pulse", l: QT_TR_NOOP("How much it pulses on the bass"), g: "sound", t: "slider", d: 0.25, min: 0, max: 1, step: 0.05 },
            { k: "ripples", l: QT_TR_NOOP("Waves on beats"), g: "sound", t: "bool", d: true },
            { k: "rippleColor", l: QT_TR_NOOP("Wave color"), g: "sound", t: "color", d: "#ccffffff", when: function (p) { return p.ripples; } },
            { k: "rippleSize", l: QT_TR_NOOP("Wave reach"), g: "sound", t: "slider", d: 1.8, min: 1.1, max: 3, step: 0.1 },
            { k: "rippleWidth", l: QT_TR_NOOP("Wave width"), g: "sound", t: "slider", d: 2, min: 0.5, max: 10, step: 0.5, when: function (p) { return p.ripples; } },
            { k: "showCover", l: QT_TR_NOOP("Album art inside the orb"), t: "bool", d: true },
            { k: "spinCover", l: QT_TR_NOOP("Spin the art"), t: "bool", d: true, when: function (p) { return p.showCover; } },
            { k: "coverSize", l: QT_TR_NOOP("Art size"), t: "slider", d: 0.8, min: 0.3, max: 1, step: 0.02, when: function (p) { return p.showCover; } },
            { k: "placeholderImage", l: QT_TR_NOOP("Image when there is no art"), t: "image", d: "", assetsOnly: true,
              when: function (p) { return p.showCover; } }
        ]
    },
    sticker: {
        label: QT_TR_NOOP("Image or GIF"), icon: "image", short: QT_TR_NOOP("A PNG, GIF or SVG of yours, or a simple shape"), size: [72, 72],
        description: QT_TR_NOOP("A PNG, GIF or SVG of yours (its background can be removed), or a simple shape like a heart or a star."),
        fields: [
            { k: "src", l: QT_TR_NOOP("Image"), g: "content", t: "image", d: "builtin:cat" },
            { k: "color", l: QT_TR_NOOP("Color"), g: "content", t: "color", d: "#ffffd6a5", when: function (p) { return String(p.src).indexOf("builtin:") === 0; } },
            { k: "color2", l: QT_TR_NOOP("Detail color"), g: "content", t: "color", d: "#ffff8fab", when: function (p) { return p.src === "builtin:cat"; } },
            { k: "fit", l: QT_TR_NOOP("Fit"), g: "layout", t: "enum", d: "contain", opts: [
                ["contain", QT_TR_NOOP("Fit inside")], ["cover", QT_TR_NOOP("Fill (crops)")], ["stretch", QT_TR_NOOP("Stretch")],
                ["tile", QT_TR_NOOP("Repeat (tiles)")], ["nineslice", QT_TR_NOOP("9-slice frame (fixed corners)")]],
              when: function (p) { return String(p.src).indexOf("builtin:") !== 0; } },
            { k: "slice", l: QT_TR_NOOP("Corner size (9-slice)"), g: "layout", t: "num", d: 16, min: 1, max: 400, when: function (p) { return p.fit === "nineslice"; } },
            { k: "tileHeight", l: QT_TR_NOOP("Height of a tile (px, 0 = the image's own)"), g: "layout", t: "num", d: 0, min: 0, max: 2000,
              when: function (p) { return isPicture(p) && p.fit === "tile"; } },
            { k: "scrollX", l: QT_TR_NOOP("Slides sideways (px per second)"), g: "motion", t: "num", d: 0, min: -400, max: 400,
              when: function (p) { return isPicture(p) && p.fit === "tile"; } },
            { k: "scrollY", l: QT_TR_NOOP("Slides down (px per second)"), g: "motion", t: "num", d: 0, min: -400, max: 400,
              when: function (p) { return isPicture(p) && p.fit === "tile"; } },
            { k: "scrollWhen", l: QT_TR_NOOP("Slides"), g: "motion", t: "enum", d: "music", opts: [["music", QT_TR_NOOP("Only while music plays")], ["always", QT_TR_NOOP("Always")]],
              when: function (p) { return isPicture(p) && p.fit === "tile" && (p.scrollX !== 0 || p.scrollY !== 0); } },
            { k: "pixelated", l: QT_TR_NOOP("Pixel art (no smoothing)"), g: "content", t: "bool", d: false, when: function (p) { return String(p.src).indexOf("builtin:") !== 0; } },
            { k: "playback", l: QT_TR_NOOP("Animated GIF"), g: "motion", t: "enum", d: "always", opts: [["always", QT_TR_NOOP("Always animating")], ["music", QT_TR_NOOP("Only while music plays")], ["never", QT_TR_NOOP("Still")]],
              when: function (p) { return String(p.src).indexOf("builtin:") !== 0; } },
            { k: "gifSpeed", l: QT_TR_NOOP("GIF speed"), g: "motion", t: "slider", d: 1, min: 0.1, max: 4, step: 0.05, when: function (p) { return String(p.src).indexOf("builtin:") !== 0; } },
            { k: "gifBeat", l: QT_TR_NOOP("GIF speeds up with the sound"), g: "motion", t: "bool", d: false, when: function (p) { return String(p.src).indexOf("builtin:") !== 0; } },
            { k: "speed", l: QT_TR_NOOP("Kitty speed"), g: "motion", t: "slider", d: 1, min: 0.2, max: 4, step: 0.1, when: function (p) { return p.src === "builtin:cat"; } },
            { k: "beatSync", l: QT_TR_NOOP("Dance to the beat"), g: "motion", t: "bool", d: true, when: function (p) { return p.src === "builtin:cat"; } },
            { k: "flip", l: QT_TR_NOOP("Mirror horizontally"), g: "layout", t: "bool", d: false },
            { k: "flipV", l: QT_TR_NOOP("Flip upside down"), g: "layout", t: "bool", d: false },
            { k: "chroma", l: QT_TR_NOOP("Remove a background color"), g: "effects", t: "bool", d: false },
            { k: "chromaColor", l: QT_TR_NOOP("Background color to remove"), g: "effects", t: "color", d: "#ff00ff00", when: function (p) { return p.chroma; } },
            { k: "chromaTolerance", l: QT_TR_NOOP("Tolerance"), g: "effects", t: "slider", d: 0.3, min: 0.01, max: 1, step: 0.01, when: function (p) { return p.chroma; } },
            { k: "hue", l: QT_TR_NOOP("Shift colors (hue)"), g: "effects", t: "num", d: 0, min: -180, max: 180 },
            { k: "hueBeat", l: QT_TR_NOOP("Colors change on beats"), g: "effects", t: "bool", d: false },
            { k: "saturation", l: QT_TR_NOOP("Saturation"), g: "effects", t: "slider", d: 1, min: 0, max: 2, step: 0.05 },
            { k: "brightness", l: QT_TR_NOOP("Brightness"), g: "effects", t: "slider", d: 0, min: -1, max: 1, step: 0.05 }
        ].concat(lookFields)
    },
    particles: {
        label: QT_TR_NOOP("Particles"), icon: "particles", short: QT_TR_NOOP("Sparkles, snow, hearts on the beat"), size: [320, 120],
        description: QT_TR_NOOP("Sparkles, snow, hearts, notes… or your own image, bursting on the beats."),
        fields: [
            { k: "kind", l: QT_TR_NOOP("Kind"), g: "content", t: "enum", d: "sparkle", opts: [
                ["sparkle", QT_TR_NOOP("Sparkles")], ["snow", QT_TR_NOOP("Snow")], ["bubbles", QT_TR_NOOP("Bubbles")], ["hearts", QT_TR_NOOP("Hearts")],
                ["notes", QT_TR_NOOP("Music notes")], ["stars", QT_TR_NOOP("Stars")], ["paws", QT_TR_NOOP("Paws")], ["image", QT_TR_NOOP("My image")]] },
            { k: "image", l: QT_TR_NOOP("Particle image"), g: "content", t: "image", d: "", assetsOnly: true, when: function (p) { return p.kind === "image"; } },
            { k: "color", l: QT_TR_NOOP("Color"), g: "content", t: "color", d: "#ffffffff" },
            { k: "direction", l: QT_TR_NOOP("Direction"), g: "motion", t: "enum", d: "up", opts: [["up", QT_TR_NOOP("Rising")], ["down", QT_TR_NOOP("Falling")], ["out", QT_TR_NOOP("Bursting out")], ["left", QT_TR_NOOP("To the left")], ["right", QT_TR_NOOP("To the right")]] },
            { k: "rate", l: QT_TR_NOOP("Amount per second"), g: "motion", t: "num", d: 6, min: 0, max: 120 },
            { k: "size", l: QT_TR_NOOP("Size"), g: "motion", t: "num", d: 12, min: 3, max: 80 },
            { k: "speed", l: QT_TR_NOOP("Speed"), g: "motion", t: "num", d: 30, min: 5, max: 300 },
            { k: "beatBurst", l: QT_TR_NOOP("Burst on beats"), g: "sound", t: "bool", d: true },
            { k: "burstCount", l: QT_TR_NOOP("Particles per beat"), g: "sound", t: "num", d: 6, min: 1, max: 60, when: function (p) { return p.beatBurst; } }
        ]
    },
    html: {
        label: QT_TR_NOOP("HTML and CSS"), icon: "code", short: QT_TR_NOOP("Paste a design from uiverse.io and friends"), size: [240, 120],
        description: QT_TR_NOOP("HTML and CSS of yours, or pasted from sites like uiverse.io: borders, cards, loaders."),
        heavy: true,
        fields: [
            { k: "html", l: "HTML", g: "content", t: "code", d: "<div class=\"box\"></div>" },
            { k: "css", l: "CSS", g: "content", t: "code", d: ".box {\n  width: 200px; height: 100px;\n  border-radius: 18px;\n  border: 3px solid #ff8fc7;\n  box-shadow: 0 0 18px #ff8fc7;\n}" },
            { k: "zoom", l: QT_TR_NOOP("Content zoom"), g: "options", t: "slider", d: 1, min: 0.25, max: 4, step: 0.05 },
            { k: "center", l: QT_TR_NOOP("Center"), g: "options", t: "bool", d: true },
            { k: "template", l: QT_TR_NOOP("Replace {title}, {artist}… with the song's data"), g: "options", t: "bool", d: true },
            { k: "interactive", l: QT_TR_NOOP("Receive the mouse (:hover effects)"), g: "options", t: "bool", d: false }
        ]
    }
};

types.liquid = {
    label: QT_TR_NOOP("Lava"), icon: "liquid", short: QT_TR_NOOP("Soft blobs that swell with the music"), size: [200, 200],
    description: QT_TR_NOOP("Soft blobs that drift, swell with the music and melt into each other, like a lava lamp."),
    fields: [
        { k: "color", l: QT_TR_NOOP("Top color"), t: "color", d: "#ffff8fc7", g: "look" },
        { k: "color2", l: QT_TR_NOOP("Bottom color"), t: "color", d: "#ff8b5cf6", g: "look" },
        { k: "blobs", l: QT_TR_NOOP("Number of blobs"), t: "num", d: 5, min: 2, max: 8, g: "motion" },
        { k: "size", l: QT_TR_NOOP("Blob size"), t: "slider", d: 1, min: 0.5, max: 2.2, step: 0.05, g: "motion" },
        { k: "speed", l: QT_TR_NOOP("Speed"), t: "slider", d: 1, min: 0.1, max: 3, step: 0.05, g: "motion" },
        { k: "react", l: QT_TR_NOOP("Swells with the music"), t: "slider", d: 0.6, min: 0, max: 1.5, step: 0.05, g: "sound" },
        { k: "outline", l: QT_TR_NOOP("Glowing edge"), t: "bool", d: false, g: "outline" },
        { k: "outlineColor", l: QT_TR_NOOP("Edge color"), t: "color", d: "#ccffffff", g: "outline", when: function (p) { return p.outline; } },
        { k: "outlineWidth", l: QT_TR_NOOP("Edge width"), t: "slider", d: 0.15, min: 0.03, max: 0.5, step: 0.01, g: "outline", when: function (p) { return p.outline; } }
    ]
};
types.volume = {
    label: QT_TR_NOOP("Volume control"), icon: "volup", short: QT_TR_NOOP("A speaker that opens a volume slider"), size: [36, 36],
    description: QT_TR_NOOP("A speaker button that opens a volume slider on hover or click. Can control only the music app."),
    fields: [
        { k: "style", l: QT_TR_NOOP("Look"), t: "enum", d: "pill", g: "content", opts: [
            ["pill", QT_TR_NOOP("Button that grows into a slider")], ["bubble", QT_TR_NOOP("Button with a pop-up slider")],
            ["slider", QT_TR_NOOP("Slider always there (fills the box)")], ["knob", QT_TR_NOOP("Rotary knob")],
            ["bars", QT_TR_NOOP("Rising bars")]] },
        { k: "image", l: QT_TR_NOOP("Image that turns instead of the knob"), t: "image", d: "", assetsOnly: true, g: "content",
          when: function (p) { return p.style === "knob"; } },
        { k: "steps", l: QT_TR_NOOP("Number of bars"), t: "num", d: 6, min: 3, max: 16, g: "look", when: function (p) { return p.style === "bars"; } },
        { k: "barRadius", l: QT_TR_NOOP("Bar roundness"), t: "num", d: 2, min: 0, max: 20, g: "look", when: function (p) { return p.style === "bars"; } },
        { k: "target", l: QT_TR_NOOP("Controls"), t: "enum", d: "app", g: "content", opts: [
            ["app", QT_TR_NOOP("Only the music app (e.g. Spotify)")], ["system", QT_TR_NOOP("The whole system")]] },
        { k: "open", l: QT_TR_NOOP("Slider opens"), t: "enum", d: "hover", g: "slider", opts: [
            ["hover", QT_TR_NOOP("On hover")], ["click", QT_TR_NOOP("On click")], ["always", QT_TR_NOOP("Always open")]],
          when: function (p) { return p.style === "pill" || p.style === "bubble"; } },
        { k: "direction", l: QT_TR_NOOP("Slider direction"), t: "enum", d: "left", g: "slider", opts: [
            ["left", QT_TR_NOOP("To the left")], ["right", QT_TR_NOOP("To the right")], ["up", QT_TR_NOOP("Up")], ["down", QT_TR_NOOP("Down")]],
          when: function (p) { return p.style === "pill" || p.style === "bubble" || p.style === "slider"; } },
        { k: "length", l: QT_TR_NOOP("Slider length"), t: "num", d: 110, min: 40, max: 600, g: "slider",
          when: function (p) { return p.style === "pill" || p.style === "bubble"; } },
        { k: "color", l: QT_TR_NOOP("Icon color"), t: "color", d: "#ffffffff", g: "look" },
        { k: "bg", l: QT_TR_NOOP("Background color"), t: "color", d: "#40000000", g: "look" },
        { k: "fillColor", l: QT_TR_NOOP("Level color"), t: "color", d: "#ffff8fc7", g: "look" },
        { k: "track", l: QT_TR_NOOP("Track color"), t: "color", d: "#33ffffff", g: "look" },
        { k: "iconScale", l: QT_TR_NOOP("Icon size"), t: "slider", d: 0.55, min: 0.2, max: 1.2, step: 0.05, g: "look" }
    ]
};

types.lyrics = {
    label: QT_TR_NOOP("Lyrics"), icon: "lyrics", short: QT_TR_NOOP("The words of the song, right on time"), size: [300, 84],
    description: QT_TR_NOOP("The words of the song, line by line, right on time. Turn it on in Settings → Music."),
    fields: [
        { k: "linesBefore", l: QT_TR_NOOP("Lines shown before the one being sung"), t: "num", d: 1, min: 0, max: 4, g: "content" },
        { k: "linesAfter", l: QT_TR_NOOP("Lines shown after it"), t: "num", d: 1, min: 0, max: 6, g: "content",
          hint: QT_TR_NOOP("0 and 0: only the line being sung, changing with a transition") },
        { k: "plainLyrics", l: QT_TR_NOOP("Lyrics without timing"), t: "enum", d: "scroll", g: "content", opts: [
            ["scroll", QT_TR_NOOP("Scroll slowly with the song")], ["static", QT_TR_NOOP("Show the first lines")], ["hide", QT_TR_NOOP("Don't show them")]] },
        { k: "font", l: QT_TR_NOOP("Font"), g: "typography", t: "font", d: "" },
        { k: "size", l: QT_TR_NOOP("Size"), g: "typography", t: "num", d: 18, min: 6, max: 120 },
        { k: "weight", l: QT_TR_NOOP("Weight"), g: "typography", t: "enum", d: "600", opts: [["300", QT_TR_NOOP("Light")], ["400", QT_TR_NOOP("Regular")], ["500", QT_TR_NOOP("Medium")], ["600", QT_TR_NOOP("Semibold")], ["700", QT_TR_NOOP("Bold")], ["900", QT_TR_NOOP("Black")]] },
        { k: "italic", l: QT_TR_NOOP("Italic"), g: "typography", t: "bool", d: false },
        { k: "uppercase", l: QT_TR_NOOP("All caps"), g: "typography", t: "bool", d: false },
        { k: "spacing", l: QT_TR_NOOP("Letter spacing"), g: "typography", t: "num", d: 0, min: -5, max: 20 },
        { k: "color", l: QT_TR_NOOP("Color of the line being sung"), g: "typography", t: "color", d: "#ffffffff" },
        { k: "otherColor", l: QT_TR_NOOP("Color of the lines to come"), g: "typography", t: "color", d: "#8cffffff",
          when: function (p) { return p.linesBefore + p.linesAfter > 0 || p.plainLyrics !== "hide"; } },
        { k: "pastColor", l: QT_TR_NOOP("Color of the lines already sung (optional)"), g: "typography", t: "color", d: "", optional: true,
          when: function (p) { return p.linesBefore > 0; } },
        { k: "otherScale", l: QT_TR_NOOP("Size of the other lines"), g: "typography", t: "slider", d: 0.78, min: 0.4, max: 1, step: 0.02,
          when: function (p) { return p.linesBefore + p.linesAfter > 0; } },
        { k: "align", l: QT_TR_NOOP("Alignment"), g: "layout", t: "enum", d: "center", opts: [["left", QT_TR_NOOP("Left")], ["center", QT_TR_NOOP("Center")], ["right", QT_TR_NOOP("Right")]] },
        { k: "overflow", l: QT_TR_NOOP("When a line does not fit"), g: "layout", t: "enum", d: "wrap", opts: [
            ["wrap", QT_TR_NOOP("Continue on the next line")], ["shrink", QT_TR_NOOP("Shrink the font")], ["elide", QT_TR_NOOP("Cut with …")]] },
        { k: "lineSpacing", l: QT_TR_NOOP("Space between lines"), g: "layout", t: "slider", d: 0.35, min: 0, max: 1.5, step: 0.05,
          when: function (p) { return p.linesBefore + p.linesAfter > 0 || p.plainLyrics !== "hide"; } },
        { k: "focus", l: QT_TR_NOOP("Line being sung sits"), g: "layout", t: "enum", d: "center", opts: [
            ["center", QT_TR_NOOP("In the middle")], ["upper", QT_TR_NOOP("In the upper third")]],
          when: function (p) { return p.linesBefore + p.linesAfter > 0; } },
        { k: "fadeEdges", l: QT_TR_NOOP("Fade the lines at the edges"), g: "layout", t: "bool", d: true,
          when: function (p) { return p.linesBefore + p.linesAfter > 0 || p.plainLyrics !== "hide"; } },
        { k: "distanceDim", l: QT_TR_NOOP("Lines further away fade"), g: "layout", t: "slider", d: 0.35, min: 0, max: 0.9, step: 0.05,
          when: function (p) { return p.linesBefore > 1 || p.linesAfter > 1; } },
        { k: "highlight", l: QT_TR_NOOP("Light up the words"), g: "effects", t: "enum", d: "auto", opts: [
            ["auto", QT_TR_NOOP("As they are sung (word by word when the lyrics know)")], ["sweep", QT_TR_NOOP("A smooth sweep along the line")],
            ["word", QT_TR_NOOP("One word at a time")], ["line", QT_TR_NOOP("The whole line at once")], ["none", QT_TR_NOOP("Don't light up")]] },
        { k: "karaokeColor", l: QT_TR_NOOP("Color of the words already sung"), g: "effects", t: "color", d: "#ffff8fc7",
          when: function (p) { return p.highlight !== "none"; } },
        { k: "highlightStyle", l: QT_TR_NOOP("The sung words get"), g: "effects", t: "enum", d: "color", opts: [
            ["color", QT_TR_NOOP("That color")], ["marker", QT_TR_NOOP("A highlighter mark of that color behind them")]],
          when: function (p) { return p.highlight !== "none"; } },
        { k: "sweepSoftness", l: QT_TR_NOOP("Softness of the light's edge"), g: "effects", t: "slider", d: 0.5, min: 0, max: 2, step: 0.05,
          when: function (p) { return p.highlight !== "none" && p.highlight !== "line" && p.linesBefore + p.linesAfter > 0; } },
        { k: "glow", l: QT_TR_NOOP("Glow of the sung words"), g: "effects", t: "slider", d: 0, min: 0, max: 1, step: 0.05,
          when: function (p) { return p.highlight !== "none" && p.highlightStyle !== "marker" && p.linesBefore + p.linesAfter > 0; } },
        { k: "distanceBlur", l: QT_TR_NOOP("Blur the other lines"), g: "effects", t: "slider", d: 0, min: 0, max: 1, step: 0.05,
          when: function (p) { return p.linesBefore + p.linesAfter > 0; } },
        { k: "scroll", l: QT_TR_NOOP("When the line changes"), g: "behavior", t: "enum", d: "smooth", opts: [
            ["smooth", QT_TR_NOOP("Scroll smoothly")], ["instant", QT_TR_NOOP("Jump")]],
          when: function (p) { return p.linesBefore + p.linesAfter > 0; } },
        { k: "scrollTime", l: QT_TR_NOOP("Scroll length (ms)"), g: "behavior", t: "num", d: 480, min: 0, max: 1200,
          when: function (p) { return p.linesBefore + p.linesAfter > 0 && p.scroll !== "instant"; } },
        { k: "scrollEasing", l: QT_TR_NOOP("Scroll motion"), g: "behavior", t: "enum", d: "smooth", opts: [
            ["smooth", QT_TR_NOOP("Smooth")], ["bounce", QT_TR_NOOP("Gentle bounce")], ["linear", QT_TR_NOOP("Steady")]],
          when: function (p) { return p.linesBefore + p.linesAfter > 0 && p.scroll !== "instant"; } },
        { k: "stagger", l: QT_TR_NOOP("Lines follow one another (ripple)"), g: "behavior", t: "bool", d: true,
          when: function (p) { return p.linesBefore + p.linesAfter > 0 && p.scroll !== "instant"; } },
        { k: "transition", l: QT_TR_NOOP("When the line changes"), g: "behavior", t: "enum", d: "slide", opts: textTransitions,
          when: function (p) { return p.linesBefore + p.linesAfter === 0; } },
        { k: "transitionTime", l: QT_TR_NOOP("Transition length (ms)"), g: "behavior", t: "num", d: 320, min: 80, max: 4000,
          when: function (p) { return p.linesBefore + p.linesAfter === 0 && p.transition !== "none"; } },
        { k: "gapIndicator", l: QT_TR_NOOP("During long breaks"), g: "behavior", t: "enum", d: "dots", opts: [
            ["dots", QT_TR_NOOP("Three dots fill up")], ["note", QT_TR_NOOP("A music note")], ["none", QT_TR_NOOP("Nothing")]],
          when: function (p) { return p.linesBefore + p.linesAfter > 0; } },
        { k: "gapMin", l: QT_TR_NOOP("A break is long from (seconds)"), g: "behavior", t: "slider", d: 4, min: 2, max: 10, step: 0.5,
          when: function (p) { return p.linesBefore + p.linesAfter > 0 && p.gapIndicator !== "none"; } },
        { k: "outline", l: QT_TR_NOOP("Outline"), g: "outline", t: "enum", d: "none", opts: [["none", QT_TR_NOOP("None")], ["outline", QT_TR_NOOP("Outline")], ["raised", QT_TR_NOOP("Raised")], ["sunken", QT_TR_NOOP("Sunken")]] },
        { k: "outlineColor", l: QT_TR_NOOP("Outline color"), g: "outline", t: "color", d: "#cc000000", when: function (p) { return p.outline !== "none"; } }
    ]
};

var order = ["frame", "cover", "text", "lyrics", "progress", "button", "volume", "visualizer", "orb", "liquid", "sticker", "particles", "html"];

// Which properties of a type are colors (album tint recolors exactly those).
var _colorKeys = {};
function isColorKey(type, key) {
    var set = _colorKeys[type];
    if (!set) {
        set = {};
        var t = types[type];
        if (t)
            for (var i = 0; i < t.fields.length; ++i)
                if (t.fields[i].t === "color")
                    set[t.fields[i].k] = true;
        _colorKeys[type] = set;
    }
    return set[key] === true;
}

var animFields = [
    { k: "type", l: QT_TR_NOOP("Animation"), t: "enum", d: "none", opts: [
        ["none", QT_TR_NOOP("None")], ["float", QT_TR_NOOP("Float")], ["bounce", QT_TR_NOOP("Bounce")], ["sway", QT_TR_NOOP("Sway (fixed base)")],
        ["swing", QT_TR_NOOP("Pendulum (fixed top)")], ["wiggle", QT_TR_NOOP("Wiggle")], ["shake", QT_TR_NOOP("Shake")], ["spin", QT_TR_NOOP("Spin")],
        ["pulse", QT_TR_NOOP("Pulse")], ["heartbeat", QT_TR_NOOP("Heartbeat")], ["breathe", QT_TR_NOOP("Breathe (opacity)")], ["blink", QT_TR_NOOP("Blink")]] },
    { k: "speed", l: QT_TR_NOOP("Speed"), t: "slider", d: 1, min: 0.1, max: 4, step: 0.05, when: function (a) { return a.type !== "none"; } },
    { k: "amount", l: QT_TR_NOOP("Intensity"), t: "slider", d: 1, min: 0.1, max: 4, step: 0.05, when: function (a) { return a.type !== "none" && a.type !== "spin"; } },
    { k: "beatSync", l: QT_TR_NOOP("Stronger with the sound"), t: "bool", d: false, when: function (a) { return a.type !== "none"; } },
    { k: "when", l: QT_TR_NOOP("Moves"), t: "enum", d: "always", opts: [["always", QT_TR_NOOP("Always")], ["music", QT_TR_NOOP("Only while music plays")]],
      when: function (a) { return a.type !== "none"; } },
    { k: "reverse", l: QT_TR_NOOP("Turn the other way"), t: "bool", d: false, when: function (a) { return a.type === "spin"; } }
];

// An element that goes along with the song instead of dancing to it: a tape that winds from reel to
// reel, the dial of a tuner, a knob made of a picture. x, y, turn and size say how far it has gone
// at the end (or at full volume); at the start it is where it was put. from and to pick the part of
// the way in which it all happens (a sunset in the last third of the song).
var followFields = [
    { k: "source", l: QT_TR_NOOP("Follows"), t: "enum", d: "none", opts: [
        ["none", QT_TR_NOOP("Nothing")], ["position", QT_TR_NOOP("The song, from start to end")],
        ["playing", QT_TR_NOOP("Playing or paused")], ["volume", QT_TR_NOOP("Music app volume")],
        ["vu", QT_TR_NOOP("A VU meter's needle")], ["vuLeft", QT_TR_NOOP("A VU meter's needle, left side")],
        ["vuRight", QT_TR_NOOP("A VU meter's needle, right side")]] },
    { k: "x", l: QT_TR_NOOP("Moves right (px)"), t: "num", d: 0, min: -2000, max: 2000, when: function (f) { return f.source !== "none"; } },
    { k: "y", l: QT_TR_NOOP("Moves down (px)"), t: "num", d: 0, min: -2000, max: 2000, when: function (f) { return f.source !== "none"; } },
    { k: "turn", l: QT_TR_NOOP("Turns (degrees)"), t: "num", d: 0, min: -3600, max: 3600, when: function (f) { return f.source !== "none"; } },
    { k: "size", l: QT_TR_NOOP("Its size at the end (1 = the same)"), t: "slider", d: 1, min: 0, max: 4, step: 0.05, when: function (f) { return f.source !== "none"; } },
    { k: "opacity", l: QT_TR_NOOP("Fades (-1 = out, 1 = in)"), t: "slider", d: 0, min: -1, max: 1, step: 0.05, when: function (f) { return f.source !== "none"; } },
    { k: "from", l: QT_TR_NOOP("From this point on (0 to 1)"), t: "slider", d: 0, min: 0, max: 1, step: 0.01, when: function (f) { return f.source !== "none"; } },
    { k: "to", l: QT_TR_NOOP("Until this point (0 to 1)"), t: "slider", d: 1, min: 0, max: 1, step: 0.01, when: function (f) { return f.source !== "none"; } },
    { k: "originX", l: QT_TR_NOOP("Turns around: across (0 = left edge)"), t: "slider", d: 0.5, min: 0, max: 1, step: 0.01, when: function (f) { return f.source !== "none"; } },
    { k: "originY", l: QT_TR_NOOP("Turns around: down (0 = top edge)"), t: "slider", d: 0.5, min: 0, max: 1, step: 0.01, when: function (f) { return f.source !== "none"; } }
];

var fxFields = [
    { k: "glow", l: QT_TR_NOOP("Glow / shadow"), t: "slider", d: 0, min: 0, max: 1, step: 0.05 },
    { k: "glowColor", l: QT_TR_NOOP("Glow color"), t: "color", d: "#aaff8fc7", when: function (f) { return f.glow > 0 || f.shadowY !== 0 || f.shadowX !== 0 || f.outlineWidth > 0; } },
    { k: "blur", l: QT_TR_NOOP("Softness (px, 0 = automatic)"), t: "num", d: 0, min: 0, max: 80, when: function (f) { return f.glow > 0 || f.shadowY !== 0 || f.shadowX !== 0; } },
    { k: "spread", l: QT_TR_NOOP("Spread"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, when: function (f) { return f.glow > 0 || f.shadowY !== 0 || f.shadowX !== 0; } },
    { k: "shadowX", l: QT_TR_NOOP("Move the shadow sideways"), t: "num", d: 0, min: -60, max: 60 },
    { k: "shadowY", l: QT_TR_NOOP("Move the shadow down"), t: "num", d: 0, min: -60, max: 60 },
    { k: "outlineWidth", l: QT_TR_NOOP("Outline around it (px)"), t: "num", d: 0, min: 0, max: 8 }
];

var reactFields = [
    { k: "source", l: QT_TR_NOOP("React to"), t: "enum", d: "none", opts: [
        ["none", QT_TR_NOOP("Nothing")], ["bass", QT_TR_NOOP("Bass")], ["mid", QT_TR_NOOP("Mids")], ["treble", QT_TR_NOOP("Treble")],
        ["level", QT_TR_NOOP("Overall volume")], ["beat", QT_TR_NOOP("Beats")],
        ["vu", QT_TR_NOOP("A VU meter's needle")], ["vuLeft", QT_TR_NOOP("A VU meter's needle, left side")],
        ["vuRight", QT_TR_NOOP("A VU meter's needle, right side")]] },
    { k: "scale", l: QT_TR_NOOP("Grow"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, when: function (r) { return r.source !== "none"; } },
    { k: "bounce", l: QT_TR_NOOP("Jump (px)"), t: "num", d: 0, min: 0, max: 80, when: function (r) { return r.source !== "none"; } },
    { k: "rotate", l: QT_TR_NOOP("Turn (degrees)"), t: "num", d: 0, min: 0, max: 180, when: function (r) { return r.source !== "none"; } },
    { k: "opacity", l: QT_TR_NOOP("Flash"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, when: function (r) { return r.source !== "none"; } },
    { k: "glow", l: QT_TR_NOOP("Glow"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, when: function (r) { return r.source !== "none"; } }
];

var showOptions = [["always", QT_TR_NOOP("Always")], ["playing", QT_TR_NOOP("Only while playing")], ["paused", QT_TR_NOOP("Only while paused")],
                   ["pausedrest", QT_TR_NOOP("Only while paused, hides on mouse hover")],
                   ["hover", QT_TR_NOOP("Only on mouse hover")], ["nothover", QT_TR_NOOP("Hides on mouse hover")],
                   ["songchange", QT_TR_NOOP("For a moment when the song changes (and on hover)")],
                   ["lyrics", QT_TR_NOOP("Only when the song has lyrics")], ["nolyrics", QT_TR_NOOP("Only when it has none")],
                   ["art", QT_TR_NOOP("Only when the song has a cover")], ["noart", QT_TR_NOOP("Only when it has no cover")]];
var clickOptions = [["none", QT_TR_NOOP("Nothing")]].concat(actions);

// A text that shows a time that counts: its digits are all the same width unless told otherwise,
// so "1:11" and "0:58" take the same room and nothing shifts every second.
// The time of day or the date, somewhere in the player.
function usesClock(skin) {
    return !!skin && !!skin.elements && skin.elements.some(function (e) {
        return e.visible !== false && e.type === "text" && /\{(time|hour|ampm|minute|weekday|day|date)\}/.test(String(e.props && e.props.text || ""));
    });
}
function clockText(text) { return /\{(position|duration|remaining|time|hour|minute)\}/.test(String(text || "")); }
function tabularDigits(props) {
    var t = props ? props.tabular : undefined;
    return t === undefined || t === null ? clockText(props ? props.text : "") : !!t;
}

var _defaults = {};

function defaults(type) {
    if (_defaults[type])
        return _defaults[type];
    var out = {};
    var t = types[type];
    if (t)
        for (var i = 0; i < t.fields.length; ++i)
            out[t.fields[i].k] = t.fields[i].d;
    _defaults[type] = out;
    return out;
}

function def(type, key) {
    var d = defaults(type);
    return d[key];
}

function groupDefaults(fields) {
    var out = {};
    for (var i = 0; i < fields.length; ++i)
        out[fields[i].k] = fields[i].d;
    return out;
}

// Properties with defaults filled in (to evaluate `when`).
function withDefaults(fields, values) {
    var out = groupDefaults(fields);
    for (var k in values)
        if (values[k] !== undefined && values[k] !== null)
            out[k] = values[k];
    return out;
}

// What a new element starts with where that isn't the default: colors of the album, or plain light
// and dark. (The defaults themselves can't change: players saved without a property look by them.)
var fresh = {
    frame: { fillType: "solid", fill: "auto:dark", fill2: "auto:main", stroke2: "auto:light" },
    cover: { placeholder: "auto:dark" },
    lyrics: { color: "#a6ffffff", otherColor: "#59ffffff", karaokeColor: "#ffffffff" },
    progress: { color: "auto:light", color2: "auto:light" },
    button: { activeColor: "auto:main" },
    volume: { fillColor: "#ffffffff" },
    visualizer: { color: "auto:main", color2: "auto:light" },
    orb: { color: "auto:light", color2: "auto:main" },
    liquid: { color: "auto:main", color2: "auto:second" },
    sticker: { src: "", color: "#ffffffff", color2: "#ffffffff" },
    particles: { kind: "snow", direction: "down" },
    html: { html: "<div class=\"box\">{title}</div>",
            css: ".box {\n  padding: 14px 18px;\n  border-radius: 8px;\n  background: #23272b;\n  color: #f2f4f5;\n  font: 600 16px sans-serif;\n}" }
};

// `name` is the (already translated) layer name shown in the layer list.
function create(type, canvas, name) {
    var t = types[type];
    var w = Math.min(t.size[0], canvas.width), h = Math.min(t.size[1], canvas.height);
    return {
        type: type,
        name: name || t.label,
        x: Math.round((canvas.width - w) / 2), y: Math.round((canvas.height - h) / 2), w: w, h: h,
        rotation: 0, opacity: 1, visible: true,
        props: Object.assign(JSON.parse(JSON.stringify(defaults(type))), fresh[type] || {}),
        fx: { glowColor: "auto:main/70" }, react: {}, anim: {}, show: "always", click: "none"
    };
}

function blankSkin(playerName, backgroundName) {
    var canvas = { width: 380, height: 150 };
    var bg = create("frame", canvas, backgroundName || "Background");
    bg.x = 10; bg.y = 10; bg.w = 360; bg.h = 130;
    return {
        format: "necos-miniplayer-skin", version: 3, // (the format this app writes: Skins.formatVersion)
        meta: { name: playerName || "My player", author: "", description: "" },
        canvas: canvas, assets: {}, elements: [bg]
    };
}

// Used to turn audio capture on only when the player needs it.
function usesAudio(skin) {
    if (!skin || !skin.elements)
        return false;
    for (var i = 0; i < skin.elements.length; ++i) {
        var e = skin.elements[i], p = e.props || {};
        if (e.visible === false)
            continue;
        if (e.type === "visualizer" || e.type === "orb")
            return true;
        if (e.react && e.react.source && e.react.source !== "none")
            return true;
        if (e.anim && e.anim.beatSync && e.anim.type && e.anim.type !== "none")
            return true;
        if (e.follow && String(e.follow.source).indexOf("vu") === 0)
            return true;
        if (e.type === "particles" && p.beatBurst !== false)
            return true;
        if (e.type === "sticker" && (p.src === undefined || p.src === "builtin:cat") && p.beatSync !== false)
            return true;
        if (e.type === "sticker" && (p.gifBeat || p.hueBeat))
            return true;
        if (e.type === "frame" && ((p.liquid && p.shape === "blob") || p.shape === "morph"))
            return true;
        if (e.type === "liquid" && p.react !== 0)
            return true;
    }
    return false;
}

// Turns the lyrics lookup on only when a player shows them, or something with or without them.
function usesLyrics(skin) {
    if (!skin || !skin.elements)
        return false;
    for (var i = 0; i < skin.elements.length; ++i)
        if ((skin.elements[i].type === "lyrics" || isOneOf(skin.elements[i].show, ["lyrics", "nolyrics"])) && skin.elements[i].visible !== false)
            return true;
    return false;
}

function usesVolume(skin) {
    if (!skin || !skin.elements)
        return false;
    for (var i = 0; i < skin.elements.length; ++i) {
        var e = skin.elements[i], p = e.props || {};
        if (e.type === "progress" && (p.source === "volume" || p.source === "appVolume"))
            return true;
        if (e.type === "text" && String(p.text).indexOf("{volume}") >= 0)
            return true;
        if (e.type === "button" && (p.action === "mute" || p.action === "volup" || p.action === "voldown"))
            return true;
        if (e.type === "volume")
            return true;
        if (e.follow && e.follow.source === "volume")
            return true;
    }
    return false;
}
