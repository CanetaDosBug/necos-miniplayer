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
    ["hide", QT_TR_NOOP("Hide the player")], ["collapse", QT_TR_NOOP("Shrink to bubble")]
];

var icons = [
    ["auto", QT_TR_NOOP("Automatic (from the action)")], ["play", QT_TR_NOOP("Play")], ["pause", QT_TR_NOOP("Pause")],
    ["previous", QT_TR_NOOP("Previous")], ["next", QT_TR_NOOP("Next")], ["seekback", QT_TR_NOOP("Rewind")],
    ["seekfwd", QT_TR_NOOP("Fast forward")], ["shuffle", QT_TR_NOOP("Shuffle")], ["repeat", QT_TR_NOOP("Repeat")],
    ["volup", QT_TR_NOOP("Volume")], ["voldown", QT_TR_NOOP("Volume low")], ["mute", QT_TR_NOOP("Mute")],
    ["heart", QT_TR_NOOP("Heart")], ["star", QT_TR_NOOP("Star")], ["note", QT_TR_NOOP("Note")], ["notes", QT_TR_NOOP("Notes")],
    ["paw", QT_TR_NOOP("Paw")], ["sparkle", QT_TR_NOOP("Sparkle")], ["open", QT_TR_NOOP("Open")],
    ["headphones", QT_TR_NOOP("Headphones")], ["cat", QT_TR_NOOP("Cat")], ["moon", QT_TR_NOOP("Moon")],
    ["bolt", QT_TR_NOOP("Bolt")], ["ghost", QT_TR_NOOP("Ghost")], ["minimize", QT_TR_NOOP("Minimize")]
];

var builtinImages = [
    ["builtin:cat", QT_TR_NOOP("Kitty (wags its tail)")], ["builtin:heart", QT_TR_NOOP("Heart")], ["builtin:star", QT_TR_NOOP("Star")],
    ["builtin:sparkle", QT_TR_NOOP("Sparkle")], ["builtin:note", QT_TR_NOOP("Music note")], ["builtin:notes", QT_TR_NOOP("Music notes")],
    ["builtin:moon", QT_TR_NOOP("Moon")], ["builtin:flower", QT_TR_NOOP("Flower")], ["builtin:bolt", QT_TR_NOOP("Bolt")],
    ["builtin:cloud", QT_TR_NOOP("Cloud")], ["builtin:crown", QT_TR_NOOP("Crown")], ["builtin:paw", QT_TR_NOOP("Paw")],
    ["builtin:bow", QT_TR_NOOP("Bow")], ["builtin:ghost", QT_TR_NOOP("Ghost")], ["builtin:headphones", QT_TR_NOOP("Headphones")]
];

// Fonts bundled with the app (they look the same on every computer).
var bundledFonts = ["Adwaita Sans", "Adwaita Mono", "Fantasque Sans Mono", "Noto Serif"];

function shapeUses(p, list) { return isOneOf(p.shape, list); }

var types = {
    frame: {
        label: QT_TR_NOOP("Shape / frame"), icon: "frame", size: [320, 120],
        description: QT_TR_NOOP("Background, border or any shape: cloud, HUD, pixel, heart, your own SVG…"),
        fields: [
            { k: "shape", l: QT_TR_NOOP("Shape"), t: "enum", d: "rounded", opts: [
                ["rounded", QT_TR_NOOP("Rounded")], ["rect", QT_TR_NOOP("Rectangle")], ["pill", QT_TR_NOOP("Pill")],
                ["circle", QT_TR_NOOP("Circle / ellipse")], ["cloud", QT_TR_NOOP("Cloud")], ["scallop", QT_TR_NOOP("Scallop")],
                ["wave", QT_TR_NOOP("Wavy")], ["blob", QT_TR_NOOP("Blob")], ["chamfer", QT_TR_NOOP("Chamfered")],
                ["tech", QT_TR_NOOP("Futuristic (HUD)")], ["brackets", QT_TR_NOOP("Corner brackets")],
                ["pixel", QT_TR_NOOP("Pixel art")], ["ticket", QT_TR_NOOP("Ticket")], ["bubble", QT_TR_NOOP("Speech bubble")],
                ["heart", QT_TR_NOOP("Heart")], ["star", QT_TR_NOOP("Star")], ["polygon", QT_TR_NOOP("Polygon")],
                ["custom", QT_TR_NOOP("My SVG (path)")], ["mask", QT_TR_NOOP("Cut out by an image")]] },
            { k: "radius", l: QT_TR_NOOP("Corner radius / cut size"), t: "num", d: 22, min: 0, max: 400,
              when: function (p) { return shapeUses(p, ["rounded", "chamfer", "tech", "brackets", "ticket", "bubble"]); } },
            { k: "bump", l: QT_TR_NOOP("Detail size"), t: "num", d: 16, min: 2, max: 120,
              when: function (p) { return shapeUses(p, ["cloud", "scallop", "wave", "pixel", "ticket", "bubble"]); } },
            { k: "sides", l: QT_TR_NOOP("Points / sides"), t: "num", d: 5, min: 3, max: 32,
              when: function (p) { return shapeUses(p, ["star", "polygon"]); } },
            { k: "inner", l: QT_TR_NOOP("Star depth"), t: "slider", d: 0.5, min: 0.1, max: 0.95, step: 0.05,
              when: function (p) { return p.shape === "star"; } },
            { k: "path", l: QT_TR_NOOP("SVG path (d attribute)"), t: "path", d: "M50 5 L95 50 L50 95 L5 50 Z",
              hint: QT_TR_NOOP("Paste the 'd' of any <path>, or import an .svg file"),
              when: function (p) { return p.shape === "custom"; } },
            { k: "viewBox", l: QT_TR_NOOP("viewBox (optional)"), t: "text", d: "", when: function (p) { return p.shape === "custom"; } },
            { k: "keepAspect", l: QT_TR_NOOP("Keep proportions"), t: "bool", d: false, when: function (p) { return p.shape === "custom"; } },
            { k: "maskImage", l: QT_TR_NOOP("Cut-out image (uses its transparency)"), t: "image", d: "", assetsOnly: true,
              when: function (p) { return p.shape === "mask"; } },
            { k: "liquid", l: QT_TR_NOOP("Liquid blob (moves with the bass)"), t: "bool", d: false, when: function (p) { return p.shape === "blob"; } },

            { k: "fillType", l: QT_TR_NOOP("Fill"), t: "enum", d: "linear", opts: [
                ["solid", QT_TR_NOOP("Solid color")], ["linear", QT_TR_NOOP("Gradient")], ["radial", QT_TR_NOOP("Radial gradient")],
                ["conic", QT_TR_NOOP("Conic gradient")], ["image", QT_TR_NOOP("Image")], ["cover", QT_TR_NOOP("Album art (blurred)")],
                ["none", QT_TR_NOOP("None")]],
              when: function (p) { return p.shape !== "brackets"; } },
            { k: "fill", l: QT_TR_NOOP("Color"), t: "color", d: "#ee1d1a2b", when: function (p) { return p.shape !== "brackets" && isOneOf(p.fillType, ["solid", "linear", "radial", "conic"]); } },
            { k: "fill2", l: QT_TR_NOOP("Color 2"), t: "color", d: "#ee2b2140", when: function (p) { return p.shape !== "brackets" && isOneOf(p.fillType, ["linear", "radial", "conic"]); } },
            { k: "fill3", l: QT_TR_NOOP("Color 3 (optional)"), t: "color", d: "", optional: true, when: function (p) { return p.shape !== "brackets" && isOneOf(p.fillType, ["linear", "radial", "conic"]); } },
            { k: "angle", l: QT_TR_NOOP("Gradient angle"), t: "num", d: 180, min: 0, max: 360, when: function (p) { return isOneOf(p.fillType, ["linear", "conic"]); } },
            { k: "spin", l: QT_TR_NOOP("Spin the gradient (seconds per turn, 0 = still)"), t: "slider", d: 0, min: 0, max: 20, step: 0.5,
              when: function (p) { return p.fillType === "conic"; } },
            { k: "fillImage", l: QT_TR_NOOP("Background image"), t: "image", d: "", assetsOnly: true, when: function (p) { return p.fillType === "image"; } },
            { k: "fillBlur", l: QT_TR_NOOP("Image blur"), t: "slider", d: 0.6, min: 0, max: 1, step: 0.05, when: function (p) { return isOneOf(p.fillType, ["image", "cover"]); } },
            { k: "fillDim", l: QT_TR_NOOP("Darken the image"), t: "slider", d: 0.35, min: 0, max: 1, step: 0.05, when: function (p) { return isOneOf(p.fillType, ["image", "cover"]); } },

            { k: "strokeType", l: QT_TR_NOOP("Border"), t: "enum", d: "solid", opts: [
                ["solid", QT_TR_NOOP("Solid color")], ["gradient", QT_TR_NOOP("Gradient")],
                ["conic", QT_TR_NOOP("Spinning gradient (neon)")], ["none", QT_TR_NOOP("No border")]],
              when: function (p) { return p.shape !== "mask"; } },
            { k: "stroke", l: QT_TR_NOOP("Border color"), t: "color", d: "#40ffffff", when: function (p) { return p.shape !== "mask" && p.strokeType !== "none"; } },
            { k: "stroke2", l: QT_TR_NOOP("Border color 2"), t: "color", d: "#ffb07cff", when: function (p) { return p.shape !== "mask" && isOneOf(p.strokeType, ["gradient", "conic"]); } },
            { k: "stroke3", l: QT_TR_NOOP("Border color 3 (optional)"), t: "color", d: "", optional: true, when: function (p) { return p.shape !== "mask" && isOneOf(p.strokeType, ["gradient", "conic"]); } },
            { k: "strokeWidth", l: QT_TR_NOOP("Border width"), t: "slider", d: 1.5, min: 0.5, max: 24, step: 0.5, when: function (p) { return p.shape !== "mask" && p.strokeType !== "none"; } },
            { k: "strokeSpin", l: QT_TR_NOOP("Neon speed (seconds per turn)"), t: "slider", d: 3, min: 0.5, max: 20, step: 0.5, when: function (p) { return p.strokeType === "conic"; } },
            { k: "dash", l: QT_TR_NOOP("Line"), t: "enum", d: "none", opts: [["none", QT_TR_NOOP("Solid")], ["dashed", QT_TR_NOOP("Dashed")], ["dotted", QT_TR_NOOP("Dotted")]],
              when: function (p) { return p.shape !== "mask" && p.strokeType !== "none"; } },
            { k: "dashSpeed", l: QT_TR_NOOP("Marching dashes"), t: "slider", d: 0, min: 0, max: 5, step: 0.25,
              when: function (p) { return p.strokeType !== "none" && p.dash !== "none"; } },
            { k: "blurBehind", l: QT_TR_NOOP("Glass: blur what is behind (KDE)"), t: "bool", d: false }
        ]
    },
    cover: {
        label: QT_TR_NOOP("Album art"), icon: "album", size: [96, 96],
        description: QT_TR_NOOP("The art of the song that is playing: square, round, spinning like vinyl…"),
        fields: [
            { k: "shape", l: QT_TR_NOOP("Shape"), t: "enum", d: "rounded", opts: [["rounded", QT_TR_NOOP("Rounded")], ["circle", QT_TR_NOOP("Circle")], ["square", QT_TR_NOOP("Square")]] },
            { k: "radius", l: QT_TR_NOOP("Corner radius"), t: "num", d: 14, min: 0, max: 200, when: function (p) { return p.shape === "rounded"; } },
            { k: "spin", l: QT_TR_NOOP("Spin like vinyl"), t: "bool", d: false },
            { k: "spinSeconds", l: QT_TR_NOOP("Seconds per turn"), t: "slider", d: 8, min: 1, max: 30, step: 0.5, when: function (p) { return p.spin; } },
            { k: "hole", l: QT_TR_NOOP("Vinyl hole"), t: "bool", d: false },
            { k: "borderWidth", l: QT_TR_NOOP("Border width"), t: "num", d: 0, min: 0, max: 30 },
            { k: "borderColor", l: QT_TR_NOOP("Border color"), t: "color", d: "#ffffffff", when: function (p) { return p.borderWidth > 0; } },
            { k: "placeholder", l: QT_TR_NOOP("Color when there is no art"), t: "color", d: "#ff8b5cf6" },
            { k: "placeholderImage", l: QT_TR_NOOP("Image when there is no art"), t: "image", d: "", assetsOnly: true }
        ]
    },
    text: {
        label: QT_TR_NOOP("Text"), icon: "text", size: [200, 24],
        description: QT_TR_NOOP("Title, artist, time, clock… or any text of yours."),
        fields: [
            { k: "text", l: QT_TR_NOOP("Text"), t: "text", d: "{title}",
              hint: "{title} {artist} {album} {position} {duration} {remaining} {player} {status} {time} {date} {volume}" },
            { k: "font", l: QT_TR_NOOP("Font"), t: "font", d: "" },
            { k: "size", l: QT_TR_NOOP("Size"), t: "num", d: 16, min: 6, max: 160 },
            { k: "color", l: QT_TR_NOOP("Color"), t: "color", d: "#ffffffff" },
            { k: "weight", l: QT_TR_NOOP("Weight"), t: "enum", d: "400", opts: [["300", QT_TR_NOOP("Light")], ["400", QT_TR_NOOP("Regular")], ["500", QT_TR_NOOP("Medium")], ["600", QT_TR_NOOP("Semibold")], ["700", QT_TR_NOOP("Bold")], ["900", QT_TR_NOOP("Black")]] },
            { k: "italic", l: QT_TR_NOOP("Italic"), t: "bool", d: false },
            { k: "uppercase", l: QT_TR_NOOP("UPPERCASE"), t: "bool", d: false },
            { k: "spacing", l: QT_TR_NOOP("Letter spacing"), t: "slider", d: 0, min: -2, max: 16, step: 0.5 },
            { k: "align", l: QT_TR_NOOP("Alignment"), t: "enum", d: "left", opts: [["left", QT_TR_NOOP("Left")], ["center", QT_TR_NOOP("Center")], ["right", QT_TR_NOOP("Right")]] },
            { k: "overflow", l: QT_TR_NOOP("When it does not fit"), t: "enum", d: "marquee", opts: [["marquee", QT_TR_NOOP("Scroll (marquee)")], ["elide", QT_TR_NOOP("Cut with …")], ["wrap", QT_TR_NOOP("Wrap lines")], ["shrink", QT_TR_NOOP("Shrink the font")]] },
            { k: "outline", l: QT_TR_NOOP("Outline"), t: "enum", d: "none", opts: [["none", QT_TR_NOOP("None")], ["outline", QT_TR_NOOP("Outline")], ["raised", QT_TR_NOOP("Raised")], ["sunken", QT_TR_NOOP("Sunken")]] },
            { k: "outlineColor", l: QT_TR_NOOP("Outline color"), t: "color", d: "#cc000000", when: function (p) { return p.outline !== "none"; } }
        ]
    },
    progress: {
        label: QT_TR_NOOP("Progress bar"), icon: "progress", size: [220, 14],
        description: QT_TR_NOOP("Song time or volume: bar, wave, ring, dots…"),
        fields: [
            { k: "source", l: QT_TR_NOOP("Shows"), t: "enum", d: "position", opts: [["position", QT_TR_NOOP("Song time")], ["volume", QT_TR_NOOP("System volume")]] },
            { k: "style", l: QT_TR_NOOP("Style"), t: "enum", d: "bar", opts: [
                ["bar", QT_TR_NOOP("Bar")], ["line", QT_TR_NOOP("Thin line")], ["glow", QT_TR_NOOP("Neon")], ["wave", QT_TR_NOOP("Wave (Android style)")],
                ["ring", QT_TR_NOOP("Ring (circle)")], ["dots", QT_TR_NOOP("Dots")], ["segments", QT_TR_NOOP("Blocks (pixel)")]] },
            { k: "color", l: QT_TR_NOOP("Color"), t: "color", d: "#ffff8fc7" },
            { k: "color2", l: QT_TR_NOOP("Color 2 (gradient)"), t: "color", d: "#ffb07cff" },
            { k: "track", l: QT_TR_NOOP("Track color"), t: "color", d: "#33ffffff" },
            { k: "thickness", l: QT_TR_NOOP("Thickness"), t: "num", d: 6, min: 1, max: 60 },
            { k: "knob", l: QT_TR_NOOP("Drag knob"), t: "bool", d: true, when: function (p) { return !isOneOf(p.style, ["dots", "segments"]); } },
            { k: "knobColor", l: QT_TR_NOOP("Knob color"), t: "color", d: "#ffffffff", when: function (p) { return p.knob && !isOneOf(p.style, ["dots", "segments"]); } },
            { k: "interactive", l: QT_TR_NOOP("Click/drag to change"), t: "bool", d: true }
        ]
    },
    button: {
        label: QT_TR_NOOP("Button"), icon: "touch", size: [40, 40],
        description: QT_TR_NOOP("Play, skip, shuffle, volume… with an icon or your own image."),
        fields: [
            { k: "action", l: QT_TR_NOOP("Action"), t: "enum", d: "playpause", opts: actions },
            { k: "style", l: QT_TR_NOOP("Style"), t: "enum", d: "circle", opts: [["plain", QT_TR_NOOP("Icon only")], ["circle", QT_TR_NOOP("Circle")], ["rounded", QT_TR_NOOP("Rounded square")], ["outline", QT_TR_NOOP("Outline")]] },
            { k: "icon", l: QT_TR_NOOP("Icon"), t: "enum", d: "auto", opts: icons },
            { k: "image", l: QT_TR_NOOP("Image instead of the icon"), t: "image", d: "", assetsOnly: true },
            { k: "imageOn", l: QT_TR_NOOP("Image while playing / on"), t: "image", d: "", assetsOnly: true, when: function (p) { return p.image !== ""; } },
            { k: "pixelated", l: QT_TR_NOOP("Pixel art (no smoothing)"), t: "bool", d: false, when: function (p) { return p.image !== ""; } },
            { k: "color", l: QT_TR_NOOP("Icon color"), t: "color", d: "#ffffffff" },
            { k: "bg", l: QT_TR_NOOP("Background color"), t: "color", d: "#33ffffff", when: function (p) { return isOneOf(p.style, ["circle", "rounded"]); } },
            { k: "activeColor", l: QT_TR_NOOP("Color when on"), t: "color", d: "#ffff8fc7" },
            { k: "iconScale", l: QT_TR_NOOP("Icon size"), t: "slider", d: 0.55, min: 0.2, max: 1.2, step: 0.05 },
            { k: "hoverGrow", l: QT_TR_NOOP("Grow on hover"), t: "bool", d: true }
        ]
    },
    visualizer: {
        label: QT_TR_NOOP("Sound visualizer"), icon: "bars", size: [200, 60],
        description: QT_TR_NOOP("Bars, waves, rays and rings that dance to the music."),
        fields: [
            { k: "style", l: QT_TR_NOOP("Style"), t: "enum", d: "bars", opts: [
                ["bars", QT_TR_NOOP("Bars")], ["mirror", QT_TR_NOOP("Mirrored bars")], ["wave", QT_TR_NOOP("Wave")], ["radial", QT_TR_NOOP("Rays (circle)")],
                ["circle", QT_TR_NOOP("Pulsing ring")], ["dots", QT_TR_NOOP("Dots (LED)")], ["scope", QT_TR_NOOP("Oscilloscope")]] },
            { k: "bands", l: QT_TR_NOOP("Number of bars"), t: "num", d: 32, min: 4, max: 96 },
            { k: "color", l: QT_TR_NOOP("Color"), t: "color", d: "#ffff8fc7" },
            { k: "color2", l: QT_TR_NOOP("Color 2"), t: "color", d: "#ff7dd3fc" },
            { k: "rainbow", l: QT_TR_NOOP("Rainbow"), t: "bool", d: false },
            { k: "symmetric", l: QT_TR_NOOP("Bass in the middle"), t: "bool", d: false, when: function (p) { return isOneOf(p.style, ["bars", "mirror", "dots", "wave"]); } },
            { k: "gap", l: QT_TR_NOOP("Gap between bars"), t: "slider", d: 0.35, min: 0, max: 0.9, step: 0.05, when: function (p) { return !isOneOf(p.style, ["wave", "circle", "scope"]); } },
            { k: "roundness", l: QT_TR_NOOP("Roundness"), t: "slider", d: 1, min: 0, max: 1, step: 0.1, when: function (p) { return !isOneOf(p.style, ["wave", "circle", "scope"]); } },
            { k: "lineWidth", l: QT_TR_NOOP("Line width"), t: "slider", d: 2, min: 0.5, max: 10, step: 0.5, when: function (p) { return isOneOf(p.style, ["wave", "circle", "scope"]); } },
            { k: "innerRadius", l: QT_TR_NOOP("Inner radius"), t: "slider", d: 0.5, min: 0.1, max: 0.9, step: 0.05, when: function (p) { return isOneOf(p.style, ["radial", "circle"]); } },
            { k: "gain", l: QT_TR_NOOP("Intensity"), t: "slider", d: 1, min: 0.2, max: 3, step: 0.1 },
            { k: "peaks", l: QT_TR_NOOP("Falling peaks"), t: "bool", d: false, when: function (p) { return p.style === "bars"; } },
            { k: "fill", l: QT_TR_NOOP("Filled"), t: "bool", d: true, when: function (p) { return isOneOf(p.style, ["wave", "circle"]); } }
        ]
    },
    orb: {
        label: QT_TR_NOOP("Bass orb"), icon: "orb", size: [140, 140],
        description: QT_TR_NOOP("The ball that pulses with the bass and sends out waves on every beat."),
        fields: [
            { k: "color", l: QT_TR_NOOP("Center color"), t: "color", d: "#ffffb3d9" },
            { k: "color2", l: QT_TR_NOOP("Edge color"), t: "color", d: "#ff8b5cf6" },
            { k: "pulse", l: QT_TR_NOOP("How much it pulses on the bass"), t: "slider", d: 0.25, min: 0, max: 1, step: 0.05 },
            { k: "ripples", l: QT_TR_NOOP("Waves on beats"), t: "bool", d: true },
            { k: "rippleColor", l: QT_TR_NOOP("Wave color"), t: "color", d: "#ccffffff", when: function (p) { return p.ripples; } },
            { k: "rippleSize", l: QT_TR_NOOP("Wave reach"), t: "slider", d: 1.8, min: 1.1, max: 3, step: 0.1 },
            { k: "rippleWidth", l: QT_TR_NOOP("Wave width"), t: "slider", d: 2, min: 0.5, max: 10, step: 0.5, when: function (p) { return p.ripples; } },
            { k: "showCover", l: QT_TR_NOOP("Album art inside the orb"), t: "bool", d: true },
            { k: "spinCover", l: QT_TR_NOOP("Spin the art"), t: "bool", d: true, when: function (p) { return p.showCover; } }
        ]
    },
    sticker: {
        label: QT_TR_NOOP("Image / GIF / sticker"), icon: "star", size: [72, 72],
        description: QT_TR_NOOP("Your GIFs and PNGs (with removable background) or built-in stickers like the kitty."),
        fields: [
            { k: "src", l: QT_TR_NOOP("Image"), t: "image", d: "builtin:cat" },
            { k: "color", l: QT_TR_NOOP("Color"), t: "color", d: "#ffffd6a5", when: function (p) { return String(p.src).indexOf("builtin:") === 0; } },
            { k: "color2", l: QT_TR_NOOP("Detail color"), t: "color", d: "#ffff8fab", when: function (p) { return p.src === "builtin:cat"; } },
            { k: "fit", l: QT_TR_NOOP("Fit"), t: "enum", d: "contain", opts: [
                ["contain", QT_TR_NOOP("Fit inside")], ["cover", QT_TR_NOOP("Fill (crops)")], ["stretch", QT_TR_NOOP("Stretch")],
                ["tile", QT_TR_NOOP("Repeat (tiles)")], ["nineslice", QT_TR_NOOP("9-slice frame (fixed corners)")]],
              when: function (p) { return String(p.src).indexOf("builtin:") !== 0; } },
            { k: "slice", l: QT_TR_NOOP("Corner size (9-slice)"), t: "num", d: 16, min: 1, max: 400, when: function (p) { return p.fit === "nineslice"; } },
            { k: "pixelated", l: QT_TR_NOOP("Pixel art (no smoothing)"), t: "bool", d: false, when: function (p) { return String(p.src).indexOf("builtin:") !== 0; } },
            { k: "playback", l: QT_TR_NOOP("Animated GIF"), t: "enum", d: "always", opts: [["always", QT_TR_NOOP("Always animating")], ["music", QT_TR_NOOP("Only while music plays")], ["never", QT_TR_NOOP("Still")]],
              when: function (p) { return String(p.src).indexOf("builtin:") !== 0; } },
            { k: "gifSpeed", l: QT_TR_NOOP("GIF speed"), t: "slider", d: 1, min: 0.1, max: 4, step: 0.05, when: function (p) { return String(p.src).indexOf("builtin:") !== 0; } },
            { k: "gifBeat", l: QT_TR_NOOP("GIF speeds up with the sound"), t: "bool", d: false, when: function (p) { return String(p.src).indexOf("builtin:") !== 0; } },
            { k: "speed", l: QT_TR_NOOP("Kitty speed"), t: "slider", d: 1, min: 0.2, max: 4, step: 0.1, when: function (p) { return p.src === "builtin:cat"; } },
            { k: "beatSync", l: QT_TR_NOOP("Dance to the beat"), t: "bool", d: true, when: function (p) { return p.src === "builtin:cat"; } },
            { k: "flip", l: QT_TR_NOOP("Mirror horizontally"), t: "bool", d: false },
            { k: "flipV", l: QT_TR_NOOP("Flip upside down"), t: "bool", d: false },
            { k: "chroma", l: QT_TR_NOOP("Remove a background color"), t: "bool", d: false },
            { k: "chromaColor", l: QT_TR_NOOP("Background color to remove"), t: "color", d: "#ff00ff00", when: function (p) { return p.chroma; } },
            { k: "chromaTolerance", l: QT_TR_NOOP("Tolerance"), t: "slider", d: 0.3, min: 0.01, max: 1, step: 0.01, when: function (p) { return p.chroma; } },
            { k: "hue", l: QT_TR_NOOP("Shift colors (hue)"), t: "num", d: 0, min: -180, max: 180 },
            { k: "hueBeat", l: QT_TR_NOOP("Colors change on beats"), t: "bool", d: false },
            { k: "saturation", l: QT_TR_NOOP("Saturation"), t: "slider", d: 1, min: 0, max: 2, step: 0.05 },
            { k: "brightness", l: QT_TR_NOOP("Brightness"), t: "slider", d: 0, min: -1, max: 1, step: 0.05 }
        ]
    },
    particles: {
        label: QT_TR_NOOP("Particles"), icon: "sparkle", size: [320, 120],
        description: QT_TR_NOOP("Sparkles, snow, hearts, notes… or your own image, bursting on the beats."),
        fields: [
            { k: "kind", l: QT_TR_NOOP("Kind"), t: "enum", d: "sparkle", opts: [
                ["sparkle", QT_TR_NOOP("Sparkles")], ["snow", QT_TR_NOOP("Snow")], ["bubbles", QT_TR_NOOP("Bubbles")], ["hearts", QT_TR_NOOP("Hearts")],
                ["notes", QT_TR_NOOP("Music notes")], ["stars", QT_TR_NOOP("Stars")], ["paws", QT_TR_NOOP("Paws")], ["image", QT_TR_NOOP("My image")]] },
            { k: "image", l: QT_TR_NOOP("Particle image"), t: "image", d: "", assetsOnly: true, when: function (p) { return p.kind === "image"; } },
            { k: "color", l: QT_TR_NOOP("Color"), t: "color", d: "#ffffffff" },
            { k: "direction", l: QT_TR_NOOP("Direction"), t: "enum", d: "up", opts: [["up", QT_TR_NOOP("Rising")], ["down", QT_TR_NOOP("Falling")], ["out", QT_TR_NOOP("Bursting out")], ["left", QT_TR_NOOP("To the left")], ["right", QT_TR_NOOP("To the right")]] },
            { k: "rate", l: QT_TR_NOOP("Amount per second"), t: "num", d: 6, min: 0, max: 120 },
            { k: "size", l: QT_TR_NOOP("Size"), t: "num", d: 12, min: 3, max: 80 },
            { k: "speed", l: QT_TR_NOOP("Speed"), t: "num", d: 30, min: 5, max: 300 },
            { k: "beatBurst", l: QT_TR_NOOP("Burst on beats"), t: "bool", d: true },
            { k: "burstCount", l: QT_TR_NOOP("Particles per beat"), t: "num", d: 6, min: 1, max: 60, when: function (p) { return p.beatBurst; } }
        ]
    },
    html: {
        label: QT_TR_NOOP("HTML/CSS (uiverse and friends)"), icon: "code", size: [240, 120],
        description: QT_TR_NOOP("Paste HTML + CSS from sites like uiverse.io: borders, cards, loaders… Endless possibilities."),
        heavy: true,
        fields: [
            { k: "html", l: "HTML", t: "code", d: "<div class=\"box\"></div>" },
            { k: "css", l: "CSS", t: "code", d: ".box {\n  width: 200px; height: 100px;\n  border-radius: 18px;\n  border: 3px solid #ff8fc7;\n  box-shadow: 0 0 18px #ff8fc7;\n}" },
            { k: "zoom", l: QT_TR_NOOP("Content zoom"), t: "slider", d: 1, min: 0.25, max: 4, step: 0.05 },
            { k: "center", l: QT_TR_NOOP("Center"), t: "bool", d: true },
            { k: "template", l: QT_TR_NOOP("Replace {title}, {artist}… with the song's data"), t: "bool", d: true },
            { k: "interactive", l: QT_TR_NOOP("Receive the mouse (:hover effects)"), t: "bool", d: false }
        ]
    }
};

var order = ["frame", "cover", "text", "progress", "button", "visualizer", "orb", "sticker", "particles", "html"];

var animFields = [
    { k: "type", l: QT_TR_NOOP("Animation"), t: "enum", d: "none", opts: [
        ["none", QT_TR_NOOP("None")], ["float", QT_TR_NOOP("Float")], ["bounce", QT_TR_NOOP("Bounce")], ["sway", QT_TR_NOOP("Sway (fixed base)")],
        ["swing", QT_TR_NOOP("Pendulum (fixed top)")], ["wiggle", QT_TR_NOOP("Wiggle")], ["shake", QT_TR_NOOP("Shake")], ["spin", QT_TR_NOOP("Spin")],
        ["pulse", QT_TR_NOOP("Pulse")], ["heartbeat", QT_TR_NOOP("Heartbeat")], ["breathe", QT_TR_NOOP("Breathe (opacity)")], ["blink", QT_TR_NOOP("Blink")]] },
    { k: "speed", l: QT_TR_NOOP("Speed"), t: "slider", d: 1, min: 0.1, max: 4, step: 0.05, when: function (a) { return a.type !== "none"; } },
    { k: "amount", l: QT_TR_NOOP("Intensity"), t: "slider", d: 1, min: 0.1, max: 4, step: 0.05, when: function (a) { return a.type !== "none" && a.type !== "spin"; } },
    { k: "beatSync", l: QT_TR_NOOP("Stronger with the sound"), t: "bool", d: false, when: function (a) { return a.type !== "none"; } }
];

var fxFields = [
    { k: "glow", l: QT_TR_NOOP("Glow / shadow"), t: "slider", d: 0, min: 0, max: 1, step: 0.05 },
    { k: "glowColor", l: QT_TR_NOOP("Glow color"), t: "color", d: "#aaff8fc7", when: function (f) { return f.glow > 0 || f.shadowY > 0; } },
    { k: "shadowY", l: QT_TR_NOOP("Move the shadow down"), t: "num", d: 0, min: 0, max: 40 }
];

var reactFields = [
    { k: "source", l: QT_TR_NOOP("React to"), t: "enum", d: "none", opts: [
        ["none", QT_TR_NOOP("Nothing")], ["bass", QT_TR_NOOP("Bass")], ["mid", QT_TR_NOOP("Mids")], ["treble", QT_TR_NOOP("Treble")],
        ["level", QT_TR_NOOP("Overall volume")], ["beat", QT_TR_NOOP("Beats")]] },
    { k: "scale", l: QT_TR_NOOP("Grow"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, when: function (r) { return r.source !== "none"; } },
    { k: "bounce", l: QT_TR_NOOP("Jump (px)"), t: "num", d: 0, min: 0, max: 80, when: function (r) { return r.source !== "none"; } },
    { k: "rotate", l: QT_TR_NOOP("Turn (degrees)"), t: "num", d: 0, min: 0, max: 180, when: function (r) { return r.source !== "none"; } },
    { k: "opacity", l: QT_TR_NOOP("Flash"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, when: function (r) { return r.source !== "none"; } },
    { k: "glow", l: QT_TR_NOOP("Glow"), t: "slider", d: 0, min: 0, max: 1, step: 0.05, when: function (r) { return r.source !== "none"; } }
];

var showOptions = [["always", QT_TR_NOOP("Always")], ["playing", QT_TR_NOOP("Only while playing")], ["paused", QT_TR_NOOP("Only while paused")],
                   ["hover", QT_TR_NOOP("Only on mouse hover")], ["nothover", QT_TR_NOOP("Hides on mouse hover")]];
var clickOptions = [["none", QT_TR_NOOP("Nothing")]].concat(actions);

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

// `name` is the (already translated) layer name shown in the layer list.
function create(type, canvas, name) {
    var t = types[type];
    var w = Math.min(t.size[0], canvas.width), h = Math.min(t.size[1], canvas.height);
    return {
        type: type,
        name: name || t.label,
        x: Math.round((canvas.width - w) / 2), y: Math.round((canvas.height - h) / 2), w: w, h: h,
        rotation: 0, opacity: 1, visible: true,
        props: JSON.parse(JSON.stringify(defaults(type))),
        fx: {}, react: {}, anim: {}, show: "always", click: "none"
    };
}

function blankSkin(playerName, backgroundName) {
    var canvas = { width: 380, height: 150 };
    var bg = create("frame", canvas, backgroundName || "Background");
    bg.x = 10; bg.y = 10; bg.w = 360; bg.h = 130;
    return {
        format: "necos-miniplayer-skin", version: 1,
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
        if (e.type === "particles" && p.beatBurst !== false)
            return true;
        if (e.type === "sticker" && (p.src === undefined || p.src === "builtin:cat") && p.beatSync !== false)
            return true;
        if (e.type === "sticker" && (p.gifBeat || p.hueBeat))
            return true;
        if (e.type === "frame" && p.liquid && p.shape === "blob")
            return true;
    }
    return false;
}

function usesVolume(skin) {
    if (!skin || !skin.elements)
        return false;
    for (var i = 0; i < skin.elements.length; ++i) {
        var e = skin.elements[i], p = e.props || {};
        if (e.type === "progress" && p.source === "volume")
            return true;
        if (e.type === "text" && String(p.text).indexOf("{volume}") >= 0)
            return true;
        if (e.type === "button" && (p.action === "mute" || p.action === "volup" || p.action === "voldown"))
            return true;
    }
    return false;
}
