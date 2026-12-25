// Bordholder til Adafruit MacroPad RP2040 – kileform med 15° hældning
// Ren OpenSCAD, ingen libraries. Alle mål i mm.
$fn = 64;            // opløsning på runde flader

/* [Printplade (MacroPad)] */
pcb_b      = 59.5;   // printpladens bredde (kort kant)
pcb_l      = 105.5;  // printpladens længde; USB-C sidder midt på den bagerste korte kant
pcb_t      = 1.6;    // printpladens tykkelse
luft       = 0.3;    // luft rundt om printpladen i lommen

/* [Holder] */
vinkel     = 15;     // hældning mod brugeren (grader)
vaeg       = 2.4;    // kantvæg rundt om printet (>= 2)
bund_t     = 3;      // materiale under lommebunden
front_h    = 3;      // ekstra højde under forkanten (holder kanten fri af bordet)

/* [M3-standoffs] */
standoff_h = 5;      // frihøjde under printpladen (plads til komponenter på undersiden)
standoff_d = 6.5;    // standoffs diameter
hul_d      = 2.7;    // hul til selvskærende M3-skrue (brug 4.2 til gevindindsats)
hul_dybde  = 10;     // hullets dybde målt fra toppen af standoff
hul_ind_x  = 4.0;    // hulcentrum fra printets langside – MÅL EFTER på dit print
hul_ind_y  = 4.0;    // hulcentrum fra printets korte kant – MÅL EFTER på dit print

/* [USB-C-kabel] */
usb_b      = 14;     // bredde på kabeludskæring bagtil (stik ca. 12 mm + luft)

/* [Gummifødder] */
fod_paa    = true;   // fordybninger til selvklæbende gummifødder
fod_d      = 10.5;   // diameter (til 10 mm fødder)
fod_dybde  = 1;      // dybde
fod_ind    = 9;      // afstand fra yderkant til fodcentrum

// ---------- Afledte mål ----------
lomme_b = pcb_b + 2*luft;
lomme_l = pcb_l + 2*luft;
ydre_b  = lomme_b + 2*vaeg;              // ca. 65 mm
ydre_l  = lomme_l + 2*vaeg;              // ca. 111 mm langs skråningen
top_h   = bund_t + standoff_h + pcb_t;   // kanten flugter med printets overside
s = sin(vinkel);
c = cos(vinkel);
dybde   = ydre_l*c + top_h*s;            // fodaftryk i dybden (ca. 110 mm)

// Placerer barn i den skrå plade-ramme (forkant ved y=0, bagkant hævet)
module skraa() {
    translate([0, top_h*s, front_h]) rotate([vinkel, 0, 0]) children();
}

// Standoff-positioner i skrå ramme
function hul_pos() = [
    for (ix = [0, 1], iy = [0, 1])
        [vaeg + luft + (ix == 0 ? hul_ind_x : pcb_b - hul_ind_x),
         vaeg + luft + (iy == 0 ? hul_ind_y : pcb_l - hul_ind_y)]
];

module krop() {
    // Massiv kile: skrå topplade + flad bund (ingen overhæng)
    hull() {
        skraa() cube([ydre_b, ydre_l, top_h]);
        cube([ydre_b, dybde, 0.01]);
    }
}

module holder() {
    difference() {
        union() {
            difference() {
                krop();
                // Lomme til printpladen
                skraa() translate([vaeg, vaeg, bund_t])
                    cube([lomme_b, lomme_l, top_h]);
                // Kabeludskæring bagtil til USB-C (helt ned til lommebunden)
                skraa() translate([ydre_b/2 - usb_b/2, ydre_l - vaeg - 1, bund_t])
                    cube([usb_b, vaeg + 2, top_h]);
            }
            // Fire standoffs
            skraa() for (p = hul_pos())
                translate([p[0], p[1], bund_t - 0.01])
                    cylinder(d = standoff_d, h = standoff_h + 0.01);
        }
        // Skruehuller M3
        skraa() for (p = hul_pos())
            translate([p[0], p[1], bund_t + standoff_h - hul_dybde])
                cylinder(d = hul_d, h = hul_dybde + 1);
        // Fordybninger til gummifødder i bunden
        if (fod_paa)
            for (fx = [fod_ind, ydre_b - fod_ind], fy = [fod_ind, dybde - fod_ind])
                translate([fx, fy, -0.01])
                    cylinder(d = fod_d, h = fod_dybde + 0.01);
    }
}

holder();
