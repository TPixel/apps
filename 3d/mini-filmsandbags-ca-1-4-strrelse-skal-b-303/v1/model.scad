// Mini film-sandsæk (saddle bag) ca. 1:4 som bogstøtte
// Liggende lomme fladt på bordet, stående lomme med plan lodret side mod bøgerne.
// Ren OpenSCAD uden libraries. Alle mål i mm.

/* [Sandsæk] */
bag_w       = 70;   // sækkens bredde (langs bogryggen)
flat_l      = 50;   // længde på den liggende lomme
vert_h      = 50;   // højde på den stående lomme (bogsiden)
pocket_t    = 22;   // tykkelse på hver lomme (fyldt, buttet)
dome_r      = 12;   // afrunding af lommernes kanter
lip         = 2.5;  // syningskant (flange) uden om lommen
flange_h    = 2.4;  // tykkelse på syningskanten
flange_r    = 3;    // hjørneradius på syningskanten

/* [Hank] */
strap_w     = 22;   // bredde på strop/hank i midten
handle_d    = 13;   // halv diagonal på hankens profil (45° flader)
handle_hole = 4.5;  // radius på hankhul (dråbeform = printbar)

/* [Bogtunge] */
tongue_l    = 35;   // tunge ind under bøgerne (0 = ingen tunge)
tongue_t    = 2;    // tungens tykkelse (>= 2)

/* [Sandfyld] */
hollow      = true; // hul indvendig til sand
wall        = 2.4;  // vægtykkelse
cav_in      = 7;    // hulrummets indryk i liggende lomme
tooth       = 12;   // tandbredde i savtakket 45° loft (ingen support)
tunnel_w    = 11;   // bredde på kanal mellem lommerne
fill_r      = 6;    // radius på påfyldningshul i bunden
cs          = 2.4;  // 45° forsænkning til prop
clr         = 0.25; // luft mellem prop og hul
show_plug   = true; // print proppen ved siden af

$fn = 64;

flat_x0 = -pocket_t - flat_l + 0.5;   // liggende lommes start (0,5 overlap)
hx = -pocket_t - 7;                    // hankens centrum x
hz = pocket_t + 6;                     // hankens centrum z

// ---------- grundformer ----------
module rrect(L, W, h, r) {
  hull() for (x = [r, L - r], y = [r, W - r]) translate([x, y, 0]) cylinder(r = r, h = h);
}

module hemi(rx, ry, rz) {
  scale([rx, ry, rz]) intersection() { sphere(r = 1); translate([-1.5, -1.5, 0]) cube(3); }
}

module dome(L, W, T) {
  hull() for (x = [lip + dome_r, L - lip - dome_r], y = [lip + dome_r, W - lip - dome_r])
    translate([x, y, 0]) hemi(dome_r, dome_r, T);
}

module pillow(L, W, T) { rrect(L, W, flange_h, flange_r); dome(L, W, T); }

module teardrop(r) {
  hull() { circle(r = r); polygon([[-r/sqrt(2), r/sqrt(2)], [r/sqrt(2), r/sqrt(2)], [0, r*sqrt(2)]]); }
}

// ---------- dele ----------
module flat_pocket() translate([flat_x0, 0, 0]) pillow(flat_l, bag_w, pocket_t);

// stående lomme: plan forside i x=0, sandet 'sætter sig' i bunden (lodret bagside = intet overhæng)
module vert_pocket() {
  rotate([0, -90, 0]) rrect(vert_h, bag_w, flange_h, flange_r);
  hull() {
    rotate([0, -90, 0]) dome(vert_h, bag_w, pocket_t);
    translate([-pocket_t, lip, 0]) rrect(pocket_t, bag_w - 2*lip, 0.01, 4);
  }
}

// strop med hank i hjørnet mellem lommerne
module strap() {
  translate([0, bag_w/2 + strap_w/2, 0]) rotate([90, 0, 0]) linear_extrude(strap_w)
    difference() {
      hull() {
        translate([hx, hz]) offset(r = 2) rotate(45) square(handle_d*sqrt(2), center = true);
        translate([hx - handle_d - 2, 0]) square([2*handle_d + 4, 0.01]);
      }
      translate([hx, hz]) teardrop(handle_hole);
    }
}

// tynd tunge ind under bøgerne, faset forkant
module tongue() {
  if (tongue_l > 0)
    translate([0, bag_w, 0]) rotate([90, 0, 0]) linear_extrude(bag_w)
      polygon([[-1, 0], [tongue_l, 0], [tongue_l, tongue_t*0.4],
               [tongue_l - tongue_t*0.6, tongue_t], [-1, tongue_t]]);
}

// ---------- hulrum til sand (alle lofter 45°) ----------
module flat_cavity() {
  span = flat_l - 2*cav_in;
  n  = max(1, round(span / tooth));
  s  = span / n;
  h  = s / 2;
  rc = dome_r + lip - cav_in;
  zb = pocket_t - wall - h - 1.5;
  translate([flat_x0, 0, 0]) intersection() {
    hull() for (x = [lip + dome_r, flat_l - lip - dome_r], y = [lip + dome_r, bag_w - lip - dome_r])
      translate([x, y, 0]) {
        translate([0, 0, wall]) cylinder(r = rc, h = zb - wall);
        translate([0, 0, zb]) cylinder(r1 = rc, r2 = max(rc - h, 0.01), h = h);
      }
    union() {
      translate([cav_in - 1, -1, wall - 1]) cube([span + 2, bag_w + 2, zb - wall + 1.01]);
      for (i = [0 : n - 1]) hull() {
        translate([cav_in + i*s, -1, zb]) cube([s, bag_w + 2, 0.01]);
        translate([cav_in + i*s + s/2 - 0.01, -1, zb + h - 0.02]) cube([0.02, bag_w + 2, 0.02]);
      }
    }
  }
}

module vert_cavity() {
  x0 = -(pocket_t - wall - 0.6);
  x1 = -wall;
  w  = x1 - x0;
  y0 = lip + dome_r - 2;
  y1 = bag_w - y0;
  ze = vert_h - lip - dome_r - 5.5;
  hull() {
    translate([x0, y0, wall]) cube([w, y1 - y0, ze - wall]);
    translate([(x0 + x1)/2 - 0.01, y0, ze + w/2 - 0.02]) cube([0.02, y1 - y0, 0.02]);
  }
}

module tunnel() {
  x0 = -pocket_t - cav_in - 2;
  tl = cav_in + 2 + 5;
  hull() {
    translate([x0, bag_w/2 - tunnel_w/2, wall]) cube([tl, tunnel_w, 3]);
    translate([x0, bag_w/2 - 0.01, wall + 3 + tunnel_w/2 - 0.02]) cube([tl, 0.02, 0.02]);
  }
}

module fill_hole() {
  translate([flat_x0 + flat_l/2, bag_w/2, -0.01]) {
    cylinder(h = cs + 0.01, r1 = fill_r + cs, r2 = fill_r);
    cylinder(h = wall + 1, r = fill_r);
  }
}

module plug() {
  cylinder(h = cs, r1 = fill_r + cs - clr, r2 = fill_r - clr);
  translate([0, 0, cs - 0.01]) cylinder(h = 3, r = fill_r - clr);
}

// ---------- samlet ----------
difference() {
  union() { flat_pocket(); vert_pocket(); strap(); tongue(); }
  if (hollow) { flat_cavity(); vert_cavity(); tunnel(); fill_hole(); }
}

if (hollow && show_plug) translate([max(tongue_l, 0) + 15, 15, 0]) plug();
