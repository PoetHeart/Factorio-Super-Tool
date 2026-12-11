// Original yaw-indexed model of a hovering laser pod. The muzzle points toward -Y.
export function podModel({box, tube, cyl, quad}) {
  const shell = [182, 193, 181], edge = [226, 215, 168], frame = [60, 74, 76];
  const gold = [218, 146, 55], fin = [91, 133, 124], glass = [113, 255, 238];
  // Sloped carapace over the coil housing.
  const ring = (x, y, z) => [[-x * .7, -y, z], [x * .7, -y, z], [x, -y * .55, z],
    [x, y * .6, z], [x * .55, y, z], [-x * .55, y, z], [-x, y * .6, z], [-x, -y * .55, z]];
  const sections = [ring(.50,.84,.12),ring(.61,.90,.30),ring(.44,.70,.60)];
  for (let layer=0; layer<2; layer++) {
    for(let i=0;i<8;i++) {const j=(i+1)%8;
      quad(sections[layer][i], sections[layer][j], sections[layer+1][j], sections[layer+1][i], layer ? shell : frame);}
  }
  for(let i=1;i<7;i++) quad(sections[2][0],sections[2][i],sections[2][i+1],sections[2][0],shell);
  box(0,.14,.60,.34,.77,.055,frame);
  for (const y of [-.09,.10,.29]) box(0,y,.658,.23,.09,.025,glass);
  for (const side of [-1,1]) {
    // Two separate stabilizer fan ducts and rear swept outriggers.
    tube([side*.42,.29,.25],[side*.87,.52,.31],.13,frame);
    cyl(side*.84,.49,.16,.18,.345,frame,20);
    cyl(side*.84,.49,.34,.09,.336,gold,20);
    cyl(side*.84,.49,.431,.026,.27,frame,20);
    for(let b=0;b<7;b++) {
      const a=b*Math.PI*2/7, cx=side*.84,cy=.49;
      quad([cx+.065*Math.cos(a),cy+.065*Math.sin(a),.475],
        [cx+.23*Math.cos(a+.15),cy+.23*Math.sin(a+.15),.463],
        [cx+.23*Math.cos(a+.53),cy+.23*Math.sin(a+.53),.463],
        [cx+.085*Math.cos(a+.49),cy+.085*Math.sin(a+.49),.488],fin);
    }
    cyl(side*.84,.49,.466,.042,.077,glass,12);
    tube([side*.50,.33,.30],[side*.73,1.08,.36],.085,edge,6,.03);
    tube([side*.27,-.34,.38],[side*.27,-1.06,.34],.115,frame,10);
    for(const y of [-.68,-.79,-.90]) tube([side*.27,y,.35],[side*.27,y-.04,.35],.139,gold,10);
  }
  tube([0,-.42,.33],[0,-1.34,.33],.205,frame,12,.148);
  tube([0,-1.17,.33],[0,-1.37,.33],.186,edge,12,.172);
  tube([0,-1.37,.33],[0,-1.392,.33],.139,frame,12);
  tube([0,-1.391,.33],[0,-1.405,.33],.099,glass,12);
}
