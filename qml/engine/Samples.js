.pragma library

// The songs a player is shown with while no music plays (the gallery, the editor, --render): real
// ones, old enough to belong to everybody, like the pictures on their covers (their authors are in
// tools/template-assets/README.md). meta.sample in a player says which one it starts with.
var songs = [
    { title: "Gymnopédie No. 1", artist: "Erik Satie", album: "Trois Gymnopédies", year: 1888, seconds: 185, art: "gymnopedie" },
    { title: "Clair de lune", artist: "Claude Debussy", album: "Suite bergamasque", year: 1905, seconds: 302, art: "clair-de-lune" },
    { title: "Maple Leaf Rag", artist: "Scott Joplin", album: "Maple Leaf Rag", year: 1899, seconds: 178, art: "maple-leaf" },
    { title: "Odeon", artist: "Ernesto Nazareth", album: "Tangos brasileiros", year: 1910, seconds: 161, art: "odeon" },
    { title: "Danse macabre", artist: "Camille Saint-Saëns", album: "Poèmes symphoniques", year: 1874, seconds: 426, art: "danse-macabre" },
    { title: "The Blue Danube", artist: "Johann Strauss II", album: "Walzer", year: 1867, seconds: 588, art: "blue-danube" },
    { title: "Corta-Jaca", artist: "Chiquinha Gonzaga", album: "Zizinha Maxixe", year: 1895, seconds: 172, art: "corta-jaca" },
    { title: "The Entertainer", artist: "Scott Joplin", album: "The Entertainer", year: 1902, seconds: 241, art: "entertainer" }
];

// The one that is i places after the first (they go around).
function song(i) { return songs[((i % songs.length) + songs.length) % songs.length]; }

// What all of them sing: "Clair de lune" (Paul Verlaine, 1869), the poem Debussy's piece is named after.
var lines = [
    "Votre âme est un paysage choisi", "Que vont charmant masques et bergamasques",
    "Jouant du luth et dansant et quasi", "Tristes sous leurs déguisements fantasques.",
    "Tout en chantant sur le mode mineur", "L'amour vainqueur et la vie opportune"
];
